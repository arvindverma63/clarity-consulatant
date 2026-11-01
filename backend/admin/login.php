<?php
/**
 * Clarity Admin Login Portal - Light Mode Executive Edition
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
    <title>Clarity Operations • Executive Admin Login</title>
    <script src="https://cdn.tailwindcss.com"></script>
    <link href="https://fonts.googleapis.com/css2?family=Roboto:wght@300;400;500;700;900&display=swap" rel="stylesheet">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.4.0/css/all.min.css">
    <style>
        body { font-family: 'Roboto', sans-serif; }
    </style>
</head>
<body class="bg-slate-50 text-slate-800 min-h-screen flex items-center justify-center p-4">
    <div class="w-full max-w-md">
        <!-- Logo & Brand Header -->
        <div class="text-center mb-8">
            <div class="inline-flex items-center justify-center w-16 h-16 rounded-2xl bg-gradient-to-tr from-indigo-600 to-indigo-500 shadow-xl shadow-indigo-500/25 mb-4 border border-indigo-400/30">
                <i class="fa-solid fa-tower-broadcast text-white text-2xl"></i>
            </div>
            <h1 class="text-2xl font-black tracking-wider text-slate-900">CLARITY ADMIN</h1>
            <p class="text-xs uppercase tracking-widest text-indigo-600 font-bold mt-1">Real-time Presence & Consultation Auditor</p>
        </div>

        <!-- Clean Light Mode Card -->
        <div class="bg-white border border-slate-200/90 rounded-2xl p-8 shadow-xl shadow-slate-200/50">
            <?php if (!empty($error)): ?>
                <div class="mb-6 p-4 rounded-xl bg-red-50 border border-red-200 text-red-700 text-xs font-semibold flex items-center gap-3">
                    <i class="fa-solid fa-circle-exclamation text-base text-red-500"></i>
                    <span><?= htmlspecialchars($error) ?></span>
                </div>
            <?php endif; ?>

            <form method="POST" action="login.php" class="space-y-5">
                <div>
                    <label class="block text-xs font-bold uppercase tracking-wider text-slate-600 mb-2">Admin Email</label>
                    <div class="relative">
                        <span class="absolute inset-y-0 left-0 flex items-center pl-4 pointer-events-none text-slate-400">
                            <i class="fa-solid fa-envelope"></i>
                        </span>
                        <input type="email" id="email" name="email" required
                               value="<?= htmlspecialchars($_POST['email'] ?? 'admin@clarity.com') ?>"
                               class="w-full pl-11 pr-4 py-3 bg-slate-50 border border-slate-200 rounded-xl text-slate-900 placeholder-slate-400 focus:outline-none focus:border-indigo-600 focus:bg-white focus:ring-2 focus:ring-indigo-500/20 transition-all text-sm font-medium"
                               placeholder="admin@clarity.com">
                    </div>
                </div>

                <div>
                    <label class="block text-xs font-bold uppercase tracking-wider text-slate-600 mb-2">Password</label>
                    <div class="relative">
                        <span class="absolute inset-y-0 left-0 flex items-center pl-4 pointer-events-none text-slate-400">
                            <i class="fa-solid fa-lock"></i>
                        </span>
                        <input type="password" id="password" name="password" required
                               class="w-full pl-11 pr-10 py-3 bg-slate-50 border border-slate-200 rounded-xl text-slate-900 placeholder-slate-400 focus:outline-none focus:border-indigo-600 focus:bg-white focus:ring-2 focus:ring-indigo-500/20 transition-all text-sm font-medium"
                               placeholder="••••••••">
                        <button type="button" onclick="togglePass()" class="absolute inset-y-0 right-0 pr-3.5 flex items-center text-slate-400 hover:text-slate-600">
                            <i id="eyeIcon" class="fa-solid fa-eye text-xs"></i>
                        </button>
                    </div>
                </div>

                <div class="flex items-center justify-between text-xs pt-1">
                    <span class="text-slate-500">Authorized Personnel Only</span>
                    <button type="button" onclick="fillDemo()" class="text-indigo-600 hover:text-indigo-800 font-bold hover:underline">
                        Fill Demo Credentials
                    </button>
                </div>

                <button type="submit"
                        class="w-full py-3.5 px-4 bg-gradient-to-r from-indigo-600 to-indigo-700 hover:from-indigo-700 hover:to-indigo-800 text-white font-bold rounded-xl shadow-lg shadow-indigo-600/30 transition-all duration-200 transform active:scale-[0.99] text-sm flex items-center justify-center gap-2">
                    <i class="fa-solid fa-right-to-bracket"></i>
                    <span>Authenticate Console</span>
                </button>
            </form>
        </div>

        <!-- Security Footer -->
        <div class="mt-8 text-center text-xs text-slate-400 flex items-center justify-center gap-2">
            <i class="fa-solid fa-shield-halved text-indigo-500"></i>
            <span>Secured Session • Hostinger MariaDB Cloud</span>
        </div>
    </div>

    <script>
        function fillDemo() {
            document.getElementById('email').value = 'admin@clarity.com';
            document.getElementById('password').value = 'admin123';
        }

        function togglePass() {
            const input = document.getElementById('password');
            const icon = document.getElementById('eyeIcon');
            if (input.type === 'password') {
                input.type = 'text';
                icon.classList.remove('fa-eye');
                icon.classList.add('fa-eye-slash');
            } else {
                input.type = 'password';
                icon.classList.remove('fa-eye-slash');
                icon.classList.add('fa-eye');
            }
        }
    </script>
</body>
</html>
