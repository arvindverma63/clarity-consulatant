<?php
/**
 * Clarity Admin Auth Guard & Auto-Provisioning Helper
 */

if (session_status() === PHP_SESSION_NONE) {
    session_start();
}

require_once __DIR__ . '/../config/database.php';

function getAdminDb() {
    static $conn = null;
    if ($conn === null) {
        $db = new Database();
        $conn = $db->getConnection();
    }
    return $conn;
}

// Auto-provision admin user and tables if missing
function ensureAdminAccount() {
    $conn = getAdminDb();
    if (!$conn) return;

    try {
        // 1. Ensure call_messages table exists
        $conn->exec("
            CREATE TABLE IF NOT EXISTS call_messages (
                id INT AUTO_INCREMENT PRIMARY KEY,
                room_id VARCHAR(100) NOT NULL,
                sender_id INT NOT NULL,
                sender_name VARCHAR(100) NULL,
                sender_role ENUM('client', 'consultant', 'system') NOT NULL DEFAULT 'client',
                call_type VARCHAR(20) NOT NULL DEFAULT 'audio',
                message TEXT NOT NULL,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                INDEX idx_msg_room (room_id),
                INDEX idx_msg_sender (sender_id)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
        ");

        // Try adding call_type column if table already existed without it
        try {
            $conn->exec("ALTER TABLE call_messages ADD COLUMN call_type VARCHAR(20) NOT NULL DEFAULT 'audio'");
        } catch (Exception $e) {
            // Already exists, ignore
        }

        // Admin accounts are no longer auto-created with a default password.
        // The first admin is created through admin/setup.php.
    } catch (Exception $e) {
        // Silently continue
    }
}

ensureAdminAccount();

/** True when at least one admin account exists in the database. */
function adminExists() {
    $conn = getAdminDb();
    if (!$conn) return true; // Don't expose setup when the DB is unreachable.
    try {
        return (bool)$conn->query("SELECT 1 FROM users WHERE role = 'admin' LIMIT 1")->fetchColumn();
    } catch (Exception $e) {
        return true;
    }
}

/** Admin ids whose password has been set by a person (not a legacy default). */
function adminPasswordIsSet($userId) {
    require_once __DIR__ . '/../helpers/settings.php';
    return AppSettings::get('admin_password_set_' . intval($userId)) === '1';
}

function markAdminPasswordSet($userId) {
    require_once __DIR__ . '/../helpers/settings.php';
    AppSettings::set(getAdminDb(), 'admin_password_set_' . intval($userId), '1');
}

function startAdminSession($user) {
    session_regenerate_id(true);
    unset($_SESSION['admin_pending_user_id']);
    $_SESSION['admin_user_id'] = $user['id'];
    $_SESSION['admin_name']    = $user['name'];
    $_SESSION['admin_email']   = $user['email'];
}

function isAdminLoggedIn() {
    return isset($_SESSION['admin_user_id']) && !empty($_SESSION['admin_user_id']);
}

function requireAdmin() {
    if (!isAdminLoggedIn()) {
        header("Location: login.php");
        exit;
    }
}
