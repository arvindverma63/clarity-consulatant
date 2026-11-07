<?php
/**
 * First-run setup: creates the first admin account. Disabled once any admin exists.
 */

require_once __DIR__ . '/auth_check.php';

if (adminExists()) {
    header("Location: login.php");
    exit;
}

if (empty($_SESSION['csrf_token'])) {
    $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
}

$error = '';
$name  = trim($_POST['name'] ?? '');
$email = trim($_POST['email'] ?? '');

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $password = $_POST['password'] ?? '';
    $confirm  = $_POST['confirm'] ?? '';
    $conn = getAdminDb();

    if (!hash_equals($_SESSION['csrf_token'], $_POST['csrf_token'] ?? '')) {
        $error = 'Session expired. Reload the page and try again.';
    } elseif ($name === '' || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
        $error = 'Enter your name and a valid email.';
    } elseif (strlen($password) < 10) {
        $error = 'Password must be at least 10 characters.';
    } elseif ($password !== $confirm) {
        $error = 'Passwords do not match.';
    } elseif (!$conn) {
        $error = 'Database connection unavailable.';
    } else {
        try {
            $exists = $conn->prepare("SELECT id FROM users WHERE email = :email LIMIT 1");
            $exists->execute([':email' => $email]);
            if ($exists->fetch()) {
                $error = 'An account with this email already exists.';
            } else {
                $conn->prepare("
                    INSERT INTO users (name, email, password_hash, role, title, category, bio, hourly_rate, rating, reviews_count, is_online)
                    VALUES (:name, :email, :hash, 'admin', 'Administrator', 'Operations', '', 0, 5, 0, 1)
                ")->execute([
                    ':name'  => $name,
                    ':email' => $email,
                    ':hash'  => password_hash($password, PASSWORD_BCRYPT),
                ]);
                $id = intval($conn->lastInsertId());
                markAdminPasswordSet($id);
                startAdminSession(['id' => $id, 'name' => $name, 'email' => $email]);
                header("Location: index.php");
                exit;
            }
        } catch (PDOException $e) {
            $error = 'Setup failed: ' . $e->getMessage();
        }
    }
}

$pageTitle = 'Create Admin Account';
$pageIntro = 'No administrator exists yet. Create the first admin account.';
$showNameEmail = true;
$showCurrent = false;
require __DIR__ . '/password_form.php';
