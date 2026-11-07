<?php
/**
 * Admin: OTP (Twilio Verify) credentials, stored in the app_settings table.
 */

require_once __DIR__ . '/auth_check.php';
require_once __DIR__ . '/../helpers/settings.php';
requireAdmin();

if (empty($_SESSION['csrf_token'])) {
    $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
}

$fields = [
    'twilio_account_sid'        => ['label' => 'Twilio Account SID', 'secret' => false, 'placeholder' => 'ACxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'],
    'twilio_auth_token'         => ['label' => 'Twilio Auth Token', 'secret' => true,  'placeholder' => ''],
    'twilio_verify_service_sid' => ['label' => 'Twilio Verify Service SID', 'secret' => false, 'placeholder' => 'VAxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'],
    'razorpay_key_id'           => ['label' => 'Razorpay Key ID', 'secret' => false, 'placeholder' => 'rzp_test_xxxxxxxxxxxxxx'],
    'razorpay_key_secret'       => ['label' => 'Razorpay Key Secret', 'secret' => true,  'placeholder' => ''],
    'imgbb_api_key'             => ['label' => 'imgbb API key (chat photos)', 'secret' => true, 'placeholder' => ''],
    'firebase_service_account'  => ['label' => 'Firebase service account JSON (for push notifications)', 'secret' => true, 'placeholder' => '', 'multiline' => true],
];

$conn = getAdminDb();
$message = '';
$isError = false;

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    if (!hash_equals($_SESSION['csrf_token'], $_POST['csrf_token'] ?? '')) {
        $message = 'Session expired. Reload the page and try again.';
        $isError = true;
    } elseif (!$conn) {
        $message = 'Database connection failed.';
        $isError = true;
    } else {
        try {
            foreach ($fields as $key => $meta) {
                $value = trim($_POST[$key] ?? '');
                // A blank secret field means "keep the saved value".
                if ($value === '' && $meta['secret']) continue;
                AppSettings::set($conn, $key, $value);
            }
            $message = 'OTP settings saved.';
        } catch (PDOException $e) {
            $message = 'Save failed: ' . $e->getMessage();
            $isError = true;
        }
    }
}

$current = [];
foreach ($fields as $key => $meta) {
    $current[$key] = (string)AppSettings::get($key, '');
}
$configured = $current['twilio_account_sid'] !== '' && $current['twilio_auth_token'] !== '' && $current['twilio_verify_service_sid'] !== '';
?>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Clarity • OTP Settings</title>
    <script src="https://cdn.tailwindcss.com"></script>
</head>
<body class="bg-slate-50 min-h-screen">
<div class="max-w-xl mx-auto px-4 py-10">
    <a href="index.php" class="text-xs font-bold text-indigo-600 hover:underline">&larr; Back to dashboard</a>

    <div class="mt-4 bg-white border border-slate-200 rounded-2xl p-6 shadow-sm">
        <div class="flex items-center justify-between pb-3 mb-5 border-b border-slate-100">
            <h1 class="font-bold text-slate-900 text-lg">API Keys (Twilio OTP &amp; Razorpay)</h1>
            <span class="px-2.5 py-1 rounded-full text-xs font-bold <?= $configured ? 'bg-emerald-100 text-emerald-700' : 'bg-amber-100 text-amber-700' ?>">
                <?= $configured ? 'Configured' : 'Not configured' ?>
            </span>
        </div>

        <?php if ($message): ?>
            <div class="mb-5 p-3 rounded-xl text-sm font-semibold <?= $isError ? 'bg-red-50 text-red-700 border border-red-200' : 'bg-emerald-50 text-emerald-700 border border-emerald-200' ?>">
                <?= htmlspecialchars($message) ?>
            </div>
        <?php endif; ?>

        <form method="post" class="space-y-4" autocomplete="off">
            <input type="hidden" name="csrf_token" value="<?= htmlspecialchars($_SESSION['csrf_token']) ?>">
            <?php foreach ($fields as $key => $meta): ?>
                <label class="block">
                    <span class="text-xs font-bold text-slate-600"><?= htmlspecialchars($meta['label']) ?></span>
                    <?php if (!empty($meta['multiline'])): ?>
                        <textarea name="<?= $key ?>" rows="5" spellcheck="false"
                                  placeholder="<?= $current[$key] !== '' ? 'Saved — leave blank to keep. Paste the whole downloaded JSON file to replace.' : 'Paste the whole JSON file from Firebase console → Project settings → Service accounts → Generate new private key' ?>"
                                  class="mt-1 w-full px-3 py-2.5 rounded-xl border border-slate-200 text-xs font-mono focus:outline-none focus:ring-2 focus:ring-indigo-500"></textarea>
                    <?php elseif ($meta['secret']): ?>
                        <input type="password" name="<?= $key ?>" value=""
                               placeholder="<?= $current[$key] !== '' ? '•••••••• saved — leave blank to keep' : 'Paste auth token' ?>"
                               class="mt-1 w-full px-3 py-2.5 rounded-xl border border-slate-200 text-sm focus:outline-none focus:ring-2 focus:ring-indigo-500">
                    <?php else: ?>
                        <input type="text" name="<?= $key ?>" value="<?= htmlspecialchars($current[$key]) ?>"
                               placeholder="<?= htmlspecialchars($meta['placeholder']) ?>"
                               class="mt-1 w-full px-3 py-2.5 rounded-xl border border-slate-200 text-sm font-mono focus:outline-none focus:ring-2 focus:ring-indigo-500">
                    <?php endif; ?>
                </label>
            <?php endforeach; ?>
            <button type="submit" class="w-full py-3 rounded-xl bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-bold">
                Save Settings
            </button>
        </form>
    </div>
</div>
</body>
</html>
