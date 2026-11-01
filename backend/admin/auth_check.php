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

        // 2. Ensure admin account
        $stmt = $conn->prepare("SELECT id, role, password_hash FROM users WHERE email = 'admin@clarity.com' LIMIT 1");
        $stmt->execute();
        $admin = $stmt->fetch();

        // Default hash for 'admin123'
        $hash = '$2y$10$4KmKlegXUnc1e3pCnxi.kO9c1HnAaLUJSlISLTgVlVdLAfzeHQ1OG';

        if (!$admin) {
            $insert = $conn->prepare("
                INSERT INTO users (name, email, password_hash, role, title, category, bio, hourly_rate, rating, reviews_count, is_online)
                VALUES ('System Administrator', 'admin@clarity.com', :hash, 'admin', 'Super Admin Monitor', 'Operations', 'Platform Operations & Active Call Monitor', 0.00, 5.00, 0, 1)
            ");
            $insert->execute([':hash' => $hash]);
        }
    } catch (Exception $e) {
        // Silently continue
    }
}

ensureAdminAccount();

function isAdminLoggedIn() {
    return isset($_SESSION['admin_user_id']) && !empty($_SESSION['admin_user_id']);
}

function requireAdmin() {
    if (!isAdminLoggedIn()) {
        header("Location: login.php");
        exit;
    }
}
