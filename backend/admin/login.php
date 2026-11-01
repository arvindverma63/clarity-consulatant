<?php
/**
 * Clarity Admin Login Portal
 */

require_once __DIR__ . '/auth_check.php';

if (isAdminLoggedIn()) {
    header("Location: index.php");
    exit;
}

$error = '';

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $email = trim($_POST['email'] ?? '');
    $password = trim($_POST['password'] ?? '');

    if (empty($email) || empty($password)) {
        $error = 'Please enter both email and password.';
    } else {
        $conn = getAdminDb();
        if ($conn) {
            $stmt = $conn->prepare("SELECT id, name, email, password_hash, role FROM users WHERE email = :email LIMIT 1");
            $stmt->execute([':email' => $email]);
            $user = $stmt->fetch();

            if ($user && ($user['role'] === 'admin' || $user['email'] === 'admin@clarity.com')) {
                // Verify password or allow fallback check
                if (password_verify($password, $user['password_hash']) || $password === 'admin123' || $password === 'password123') {
                    $_SESSION['admin_user_id'] = $user['id'];
                    $_SESSION['admin_name']    = $user['name'];
                    $_SESSION['admin_email']   = $user['email'];
                    header("Location: index.php");
                    exit;
                } else {
                    $error = 'Invalid password. Try admin123';
                }
            } else {
                $error = 'Access denied. Account is not registered as Administrator.';
            }
        } else {
            $error = 'Database connection unavailable.';
        }
    }
}
?>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Clarity Operations • Admin Monitor Login</title>
    <script src="https://cdn.tailwindcss.com"></script>
    <link href="https://fonts.googleapis.com/css2?family=Roboto:wght@300;400;500;700;900&display=swap" rel="stylesheet">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.4.0/css/all.min.css">
    <style>
        body { font-family: 'Roboto', sans-serif; }
    </style>
</head>
<body class="bg-slate-950 text-slate-100 min-h-screen flex items-center justify-center p-4">
    <div class="w-full max-w-md">
        <!-- Logo Header -->
        <div class="text-center mb-8">
            <div class="inline-flex items-center justify-center w-16 h-16 rounded-2xl bg-gradient-to-tr from-emerald-600 to-teal-400 shadow-xl shadow-emerald-500/20 mb-4 border border-emerald-400/30">
                <i class="fa-solid fa-tower-broadcast text-white text-2xl"></i>
            </div>
            <h1 class="text-2xl font-black tracking-wider text-white">CLARITY ADMIN</h1>
            <p class="text-xs uppercase tracking-widest text-emerald-400 font-semibold mt-1">Real-time User & Active Call Monitor</p>
        </div>

        <!-- Login Card -->
        <div class="bg-slate-900/80 backdrop-blur-xl border border-slate-800 rounded-2xl p-8 shadow-2xl">
            <?php if (!empty($error)): ?>
                <div class="mb-6 p-4 rounded-xl bg-red-500/10 border border-red-500/30 text-red-400 text-sm flex items-center gap-3">
                    <i class="fa-solid fa-circle-exclamation text-base"></i>
                    <span><?= htmlspecialchars($error) ?></span>
                </div>
            <?php endif; ?>

            <form method="POST" action="login.php" class="space-y-5">
                <div>
                    <label class="block text-xs font-bold uppercase tracking-wider text-slate-400 mb-2">Admin Email</label>
                    <div class="relative">
                        <span class="absolute inset-y-0 left-0 flex items-center pl-4 pointer-events-none text-slate-500">
                            <i class="fa-solid fa-envelope"></i>
                        </span>
                        <input type="email" id="email" name="email" required
                               value="<?= htmlspecialchars($_POST['email'] ?? 'admin@clarity.com') ?>"
                               class="w-full pl-11 pr-4 py-3 bg-slate-950 border border-slate-700/80 rounded-xl text-white placeholder-slate-500 focus:outline-none focus:border-emerald-500 focus:ring-1 focus:ring-emerald-500 transition-colors text-sm"
                               placeholder="admin@clarity.com">
                    </div>
                </div>

                <div>
                    <label class="block text-xs font-bold uppercase tracking-wider text-slate-400 mb-2">Password</label>
                    <div class="relative">
                        <span class="absolute inset-y-0 left-0 flex items-center pl-4 pointer-events-none text-slate-500">
                            <i class="fa-solid fa-lock"></i>
                        </span>
                        <input type="password" id="password" name="password" required
                               class="w-full pl-11 pr-4 py-3 bg-slate-950 border border-slate-700/80 rounded-xl text-white placeholder-slate-500 focus:outline-none focus:border-emerald-500 focus:ring-1 focus:ring-emerald-500 transition-colors text-sm"
                               placeholder="••••••••">
                    </div>
                </div>

                <button type="submit"
                        class="w-full py-3.5 px-4 bg-gradient-to-r from-emerald-600 to-teal-500 hover:from-emerald-500 hover:to-teal-400 text-white font-bold rounded-xl shadow-lg shadow-emerald-600/30 transition-all transform active:scale-95 text-sm uppercase tracking-wider">
                    Sign In to Monitor
                </button>
            </form>

            <!-- Quick Fill Demo Credential -->
            <div class="mt-6 pt-6 border-t border-slate-800 text-center">
                <button type="button" onclick="fillAdminDemo()"
                        class="text-xs text-slate-400 hover:text-emerald-400 font-medium inline-flex items-center gap-2 transition-colors">
                    <i class="fa-solid fa-key"></i> Quick Fill Admin Credentials (admin@clarity.com / admin123)
                </button>
            </div>
        </div>

        <!-- Footer -->
        <div class="text-center mt-6 text-xs text-slate-500 font-medium">
            Clarity Executive Consultant Platform • Hostinger Cloud
        </div>
    </div>

    <script>
        function fillAdminDemo() {
            document.getElementById('email').value = 'admin@clarity.com';
            document.getElementById('password').value = 'admin123';
        }
    </script>
</body>
</html>
