<?php
/**
 * Shared form view for setup.php and change_password.php.
 * Expects: $pageTitle, $pageIntro, $showNameEmail, $showCurrent, $error, optional $success, $name, $email.
 */
if (!isset($pageTitle)) {
    http_response_code(404);
    exit;
}
require_once __DIR__ . '/_auth_page.php';
$inputClass = auth_input_class();

auth_page_open($pageTitle, $pageIntro, $error ?? '', $success ?? '');
?>
<form method="post" class="space-y-4">
    <input type="hidden" name="csrf_token" value="<?= htmlspecialchars($_SESSION['csrf_token']) ?>">
    <?php if ($showNameEmail): ?>
        <label class="block"><span class="text-sm font-medium text-slate-700">Name</span>
            <input type="text" name="name" required value="<?= htmlspecialchars($name ?? '') ?>" class="<?= $inputClass ?>"></label>
        <label class="block"><span class="text-sm font-medium text-slate-700">Email</span>
            <input type="email" name="email" required value="<?= htmlspecialchars($email ?? '') ?>" class="<?= $inputClass ?>"></label>
    <?php endif; ?>
    <?php if ($showCurrent): ?>
        <label class="block"><span class="text-sm font-medium text-slate-700">Current password</span>
            <input type="password" name="current" required autocomplete="current-password" class="<?= $inputClass ?>"></label>
    <?php endif; ?>
    <label class="block"><span class="text-sm font-medium text-slate-700">New password</span>
        <input type="password" name="password" required minlength="10" autocomplete="new-password" class="<?= $inputClass ?>">
        <span class="text-xs text-slate-500">At least 10 characters.</span></label>
    <label class="block"><span class="text-sm font-medium text-slate-700">Confirm new password</span>
        <input type="password" name="confirm" required minlength="10" autocomplete="new-password" class="<?= $inputClass ?>"></label>
    <button type="submit" class="w-full py-2.5 rounded-lg bg-teal-700 hover:bg-teal-800 text-white text-sm font-semibold">Save</button>
</form>
<?php
auth_page_close(isAdminLoggedIn() ? '<a href="index.php" class="text-teal-700 font-medium">← Back to dashboard</a>' : '');
