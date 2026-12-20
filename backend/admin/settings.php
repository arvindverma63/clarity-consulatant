<?php
/**
 * Admin: API keys for third-party services, stored in the app_settings table.
 * Secret fields are never shown again; leave them blank to keep the saved value.
 */

require __DIR__ . '/_layout.php';
require_once __DIR__ . '/../helpers/settings.php';

$groups = [
    'Google sign-in' => [
        'google_web_client_id' => ['label' => 'Web client ID', 'secret' => false, 'placeholder' => 'xxxxxxxx.apps.googleusercontent.com (client_type 3 in google-services.json)'],
    ],
    'MSG91 (SMS sign-in codes)' => [
        'msg91_auth_key'     => ['label' => 'Auth key', 'secret' => true],
        'msg91_widget_id'    => ['label' => 'OTP widget ID', 'secret' => false, 'placeholder' => 'From MSG91 → OTP → Widget'],
        'msg91_widget_token' => ['label' => 'Widget token (tokenAuth)', 'secret' => false, 'placeholder' => 'From the same widget page, with Mobile Integration on'],
    ],
    'MSG91 without the widget (optional, only if no widget is set)' => [
        'msg91_template_id' => ['label' => 'OTP template ID', 'secret' => false, 'placeholder' => 'From MSG91 → OTP → Templates (DLT-approved)'],
    ],
    'Twilio (backup for sign-in codes, used only if MSG91 is not set)' => [
        'twilio_account_sid'        => ['label' => 'Account SID', 'secret' => false, 'placeholder' => 'ACxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'],
        'twilio_auth_token'         => ['label' => 'Auth token', 'secret' => true],
        'twilio_verify_service_sid' => ['label' => 'Verify service SID', 'secret' => false, 'placeholder' => 'VAxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'],
    ],
    'Razorpay (payments)' => [
        'razorpay_key_id'     => ['label' => 'Key ID', 'secret' => false, 'placeholder' => 'rzp_test_… or rzp_live_…'],
        'razorpay_key_secret' => ['label' => 'Key secret', 'secret' => true],
    ],
    'imgbb (chat and thread photos)' => [
        'imgbb_api_key' => ['label' => 'API key', 'secret' => true],
    ],
    'Giphy (GIF search in thread comments)' => [
        'giphy_api_key' => ['label' => 'API key', 'secret' => true],
    ],
    'Firebase (push notifications)' => [
        'firebase_service_account' => ['label' => 'Service account JSON', 'secret' => true, 'multiline' => true],
    ],
    'Google Play review login (no SMS for these numbers; leave the code empty to turn off)' => [
        'review_client_phone' => ['label' => 'Reviewer number for the Ank Talks app', 'secret' => false, 'placeholder' => 'e.g. 9000000001 (a number no real person uses)'],
        'review_expert_phone' => ['label' => 'Reviewer number for the Ank Talks Expert app', 'secret' => false, 'placeholder' => 'e.g. 9000000002'],
        'review_login_code'   => ['label' => 'Fixed sign-in code for both numbers', 'secret' => false, 'placeholder' => '6 digits, e.g. 482916. Not 123456'],
    ],
];

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    require_post_csrf();
    try {
        foreach ($groups as $fields) {
            foreach ($fields as $key => $meta) {
                if (!array_key_exists($key, $_POST)) continue;
                $value = trim($_POST[$key]);
                if ($value === '' && $meta['secret']) continue; // keep saved secret
                if ($key === 'firebase_service_account' && $value !== '') {
                    $sa = json_decode($value, true);
                    if (!is_array($sa) || ($sa['type'] ?? '') !== 'service_account' || empty($sa['private_key'])) {
                        throw new InvalidArgumentException('The Firebase value must be the full service account JSON file.');
                    }
                    AppSettings::set($conn, 'fcm_access_token_exp', '0'); // force a new token
                }
                if ($key === 'review_login_code' && $value !== '' && !preg_match('/^\d{6}$/', $value)) {
                    throw new InvalidArgumentException('The review sign-in code must be exactly 6 digits.');
                }
                AppSettings::set($conn, $key, $value);
            }
        }
        AppSettings::set($conn, 'review_login_failures', '0'); // saving unlocks a locked review login
        flash('Settings saved.');
    } catch (InvalidArgumentException $e) {
        flash($e->getMessage(), 'error');
    } catch (PDOException $e) {
        flash('Save failed: ' . $e->getMessage(), 'error');
    }
    redirect_back('settings.php');
}

$current = [];
foreach ($groups as $fields) {
    foreach (array_keys($fields) as $key) {
        $current[$key] = (string)AppSettings::get($key, '');
    }
}
$inputCls = 'mt-1 w-full px-3 py-2 rounded-lg border border-slate-200 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500';

admin_header('API keys', 'settings', 'Credentials for SMS, payments, photos and push notifications');
?>

<form method="post" autocomplete="off" class="max-w-3xl space-y-6">
    <?= csrf_field() ?>
    <?php foreach ($groups as $title => $fields):
        $configured = true;
        foreach (array_keys($fields) as $k) if ($current[$k] === '') $configured = false;
        $extra = '';
        if ($title === 'Razorpay (payments)' && $current['razorpay_key_id'] !== '') {
            $extra = strpos($current['razorpay_key_id'], 'rzp_live_') === 0 ? ' ' . badge('Live', 'green') : ' ' . badge('Test mode', 'amber');
        }
        card_open($title, ($configured ? badge('Configured', 'green') : badge('Not set', 'amber')) . $extra);
    ?>
        <div class="space-y-4">
        <?php foreach ($fields as $key => $meta): $saved = $current[$key] !== ''; ?>
            <label class="block">
                <span class="text-sm font-medium text-slate-700"><?= e($meta['label']) ?></span>
                <?php if (!empty($meta['multiline'])): ?>
                    <textarea name="<?= $key ?>" rows="4" spellcheck="false" class="<?= $inputCls ?> font-mono text-xs"
                              placeholder="<?= $saved ? 'Saved. Leave blank to keep it, or paste a new JSON file to replace it.' : 'Paste the whole JSON file from Firebase console → Project settings → Service accounts' ?>"></textarea>
                <?php elseif ($meta['secret']): ?>
                    <input type="password" name="<?= $key ?>" value="" class="<?= $inputCls ?>"
                           placeholder="<?= $saved ? '•••••••• saved. Leave blank to keep it' : 'Not set' ?>">
                <?php else: ?>
                    <input type="text" name="<?= $key ?>" value="<?= e($current[$key]) ?>" placeholder="<?= e($meta['placeholder'] ?? '') ?>" class="<?= $inputCls ?> font-mono">
                <?php endif; ?>
            </label>
        <?php endforeach; ?>
        </div>
    <?php card_close(); endforeach; ?>

    <div class="flex items-center gap-3">
        <button class="px-5 py-2.5 rounded-lg bg-brand-600 hover:bg-brand-700 text-white text-sm font-semibold">Save settings</button>
        <span class="text-xs text-slate-500">Secret values are never shown again after saving.</span>
    </div>
</form>

<?php admin_footer();
