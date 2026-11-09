<?php
/**
 * Admin sign-in. Passwords are verified against the bcrypt hash in the users table.
 */

require_once __DIR__ . '/auth_check.php';
require_once __DIR__ . '/_auth_page.php';

if (isAdminLoggedIn()) {
    header("Location: index.php");
    exit;
}

if (!adminExists()) {
    header("Location: setup.php");
    exit;
}

$error = '';
$email = trim($_POST['email'] ?? '');

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $password = $_POST['password'] ?? '';

    if ($email === '' || $password === '') {
        $error = 'Enter your email and password.';
    } else {
        $conn = getAdminDb();
        if ($conn) {
            $stmt = $conn->prepare("SELECT id, name, email, password_hash, role FROM users WHERE email = :email AND role = 'admin' LIMIT 1");
            $stmt->execute([':email' => $email]);
            $user = $stmt->fetch();

            if ($user && password_verify($password, $user['password_hash'])) {
                if (!adminPasswordIsSet($user['id'])) {
                    // Legacy/default password: must choose a new one before getting access.
                    session_regenerate_id(true);
                    $_SESSION['admin_pending_user_id'] = $user['id'];
                    header("Location: change_password.php");
                    exit;
                }
                startAdminSession($user);
                header("Location: index.php");
                exit;
            }
            usleep(400000); // slow down password guessing a little
            $error = 'Invalid email or password.';
        } else {
            $error = 'Database connection unavailable.';
        }
    }
}

$cls = auth_input_class();
auth_page_open('Sign in', 'Use your Ank Talks administrator account.', $error);
?>
<form method="post" action="login.php" class="space-y-4">
    <label class="block"><span class="text-sm font-medium text-slate-700">Email</span>
        <input type="email" name="email" required autofocus autocomplete="username" value="<?= htmlspecialchars($email) ?>" class="<?= $cls ?>"></label>
    <label class="block"><span class="text-sm font-medium text-slate-700">Password</span>
        <input type="password" name="password" required autocomplete="current-password" class="<?= $cls ?>"></label>
    <button type="submit" class="w-full py-2.5 rounded-lg bg-teal-700 hover:bg-teal-800 text-white text-sm font-semibold">Sign in</button>
</form>
<?php
auth_page_close('Authorized personnel only');
