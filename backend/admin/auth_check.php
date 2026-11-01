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

// Auto-provision admin user if missing
function ensureAdminAccount() {
    $conn = getAdminDb();
    if (!$conn) return;

    try {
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
