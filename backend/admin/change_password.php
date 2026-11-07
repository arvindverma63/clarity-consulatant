<?php
/**
 * Change the admin password. Also forced after logging in with a legacy/default password.
 */

require_once __DIR__ . '/auth_check.php';

$userId = $_SESSION['admin_user_id'] ?? $_SESSION['admin_pending_user_id'] ?? null;
if (!$userId) {
    header("Location: login.php");
    exit;
}
$forced = !isAdminLoggedIn();

if (empty($_SESSION['csrf_token'])) {
    $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
}

$conn = getAdminDb();
$error = '';
$success = '';

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $current  = $_POST['current'] ?? '';
    $password = $_POST['password'] ?? '';
    $confirm  = $_POST['confirm'] ?? '';

    $user = null;
    if ($conn) {
        $stmt = $conn->prepare("SELECT id, name, email, password_hash FROM users WHERE id = :id AND role = 'admin' LIMIT 1");
        $stmt->execute([':id' => $userId]);
        $user = $stmt->fetch();
    }

    if (!hash_equals($_SESSION['csrf_token'], $_POST['csrf_token'] ?? '')) {
        $error = 'Session expired. Reload the page and try again.';
    } elseif (!$user) {
        $error = 'Admin account not found.';
    } elseif (!password_verify($current, $user['password_hash'])) {
        $error = 'Current password is incorrect.';
    } elseif (strlen($password) < 10) {
        $error = 'New password must be at least 10 characters.';
    } elseif ($password !== $confirm) {
        $error = 'Passwords do not match.';
    } elseif ($password === $current) {
        $error = 'Choose a password different from the current one.';
    } else {
        try {
            $conn->prepare("UPDATE users SET password_hash = :hash WHERE id = :id")
                 ->execute([':hash' => password_hash($password, PASSWORD_BCRYPT), ':id' => $user['id']]);
            markAdminPasswordSet($user['id']);
            if ($forced) {
                startAdminSession($user);
                header("Location: index.php");
                exit;
            }
            $success = 'Password updated.';
        } catch (PDOException $e) {
            $error = 'Update failed: ' . $e->getMessage();
        }
    }
}

$pageTitle = 'Change Admin Password';
$pageIntro = $forced
    ? 'This account still uses an old default password. Set a new one to continue.'
    : 'Update the password for your admin account.';
$showNameEmail = false;
$showCurrent = true;
require __DIR__ . '/password_form.php';
