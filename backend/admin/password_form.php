<?php
/**
 * Shared form view for setup.php and change_password.php.
 * Expects: $pageTitle, $pageIntro, $showNameEmail, $showCurrent, $error, optional $success, $name, $email.
 */
if (!isset($pageTitle)) {
    http_response_code(404);
    exit;
}
$inputClass = 'w-full px-3 py-2.5 rounded-xl border border-slate-200 text-sm focus:outline-none focus:ring-2 focus:ring-indigo-500';
?>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Clarity • <?= htmlspecialchars($pageTitle) ?></title>
    <script src="https://cdn.tailwindcss.com"></script>
</head>
<body class="bg-slate-50 min-h-screen flex items-center justify-center p-4">
<div class="w-full max-w-md">
    <?php if (isAdminLoggedIn()): ?>
        <a href="index.php" class="text-xs font-bold text-indigo-600 hover:underline">&larr; Back to dashboard</a>
    <?php endif; ?>
    <div class="mt-4 bg-white border border-slate-200 rounded-2xl p-8 shadow-xl shadow-slate-200/50">
        <h1 class="font-black text-slate-900 text-xl"><?= htmlspecialchars($pageTitle) ?></h1>
        <p class="text-sm text-slate-500 mt-1 mb-6"><?= htmlspecialchars($pageIntro) ?></p>

        <?php if (!empty($error)): ?>
            <div class="mb-5 p-3 rounded-xl bg-red-50 border border-red-200 text-red-700 text-sm font-semibold"><?= htmlspecialchars($error) ?></div>
        <?php elseif (!empty($success)): ?>
            <div class="mb-5 p-3 rounded-xl bg-emerald-50 border border-emerald-200 text-emerald-700 text-sm font-semibold"><?= htmlspecialchars($success) ?></div>
        <?php endif; ?>

        <form method="post" class="space-y-4">
            <input type="hidden" name="csrf_token" value="<?= htmlspecialchars($_SESSION['csrf_token']) ?>">
            <?php if ($showNameEmail): ?>
                <label class="block"><span class="text-xs font-bold text-slate-600">Name</span>
                    <input type="text" name="name" required value="<?= htmlspecialchars($name ?? '') ?>" class="mt-1 <?= $inputClass ?>"></label>
                <label class="block"><span class="text-xs font-bold text-slate-600">Email</span>
                    <input type="email" name="email" required value="<?= htmlspecialchars($email ?? '') ?>" class="mt-1 <?= $inputClass ?>"></label>
            <?php endif; ?>
            <?php if ($showCurrent): ?>
                <label class="block"><span class="text-xs font-bold text-slate-600">Current password</span>
                    <input type="password" name="current" required autocomplete="current-password" class="mt-1 <?= $inputClass ?>"></label>
            <?php endif; ?>
            <label class="block"><span class="text-xs font-bold text-slate-600">New password (min 10 characters)</span>
                <input type="password" name="password" required minlength="10" autocomplete="new-password" class="mt-1 <?= $inputClass ?>"></label>
            <label class="block"><span class="text-xs font-bold text-slate-600">Confirm new password</span>
                <input type="password" name="confirm" required minlength="10" autocomplete="new-password" class="mt-1 <?= $inputClass ?>"></label>
            <button type="submit" class="w-full py-3 rounded-xl bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-bold">Save</button>
        </form>
    </div>
</div>
</body>
</html>
