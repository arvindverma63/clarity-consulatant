<?php
/**
 * Branded shell for admin sign-in screens (login, first-run setup, password change).
 * Usage: auth_page_open('Title', 'Intro'); ...form...; auth_page_close();
 */

function auth_page_open($title, $intro = '', $error = '', $success = '') {
    ?>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <meta name="robots" content="noindex">
    <title><?= htmlspecialchars($title) ?> · Clarity Admin</title>
    <script src="https://cdn.tailwindcss.com"></script>
    <link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&display=swap" rel="stylesheet">
    <script>tailwind.config = { theme: { extend: { fontFamily: { sans: ['Inter', 'system-ui', 'sans-serif'] } } } };</script>
</head>
<body class="bg-slate-50 text-slate-800 antialiased min-h-screen flex items-center justify-center p-4">
<div class="w-full max-w-sm">
    <div class="flex items-center gap-3 mb-8">
        <svg width="40" height="40" viewBox="0 0 1024 1024" aria-hidden="true"><rect width="1024" height="1024" rx="230" fill="#0F766E"/><g transform="translate(512 512) scale(0.92) translate(-512 -512)"><path d="M699.7 669.5 A245 245 0 1 1 699.7 354.5" fill="none" stroke="#fff" stroke-width="110" stroke-linecap="round"/><circle cx="757" cy="512" r="55" fill="#5EEAD4"/></g></svg>
        <div>
            <div class="font-semibold text-slate-900 leading-tight">Clarity</div>
            <div class="text-xs text-slate-500 leading-tight">Admin console</div>
        </div>
    </div>
    <div class="bg-white border border-slate-200 rounded-2xl p-6 shadow-sm">
        <h1 class="text-xl font-semibold text-slate-900"><?= htmlspecialchars($title) ?></h1>
        <?php if ($intro): ?><p class="text-sm text-slate-500 mt-1"><?= htmlspecialchars($intro) ?></p><?php endif; ?>
        <?php if ($error): ?>
            <div class="mt-4 px-3 py-2.5 rounded-lg bg-red-50 border border-red-200 text-red-800 text-sm"><?= htmlspecialchars($error) ?></div>
        <?php elseif ($success): ?>
            <div class="mt-4 px-3 py-2.5 rounded-lg bg-emerald-50 border border-emerald-200 text-emerald-800 text-sm"><?= htmlspecialchars($success) ?></div>
        <?php endif; ?>
        <div class="mt-5">
<?php
}

function auth_page_close($footer = '') {
    ?>
        </div>
    </div>
    <?php if ($footer): ?><div class="mt-6 text-center text-xs text-slate-500"><?= $footer ?></div><?php endif; ?>
</div>
</body>
</html>
<?php
}

function auth_input_class() {
    return 'mt-1 w-full px-3 py-2.5 rounded-lg border border-slate-200 text-sm focus:outline-none focus:ring-2 focus:ring-teal-600';
}
