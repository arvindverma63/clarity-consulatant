<?php
/**
 * Admin: consultants. Link a mobile number (used for OTP sign-in in the consultant app)
 * and add new consultants.
 */

require_once __DIR__ . '/auth_check.php';
require_once __DIR__ . '/../helpers/phone_auth_helper.php';
requireAdmin();

if (empty($_SESSION['csrf_token'])) {
    $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
}

$conn = getAdminDb();
$message = '';
$isError = false;

if ($conn) {
    PhoneAuthHelper::ensurePhoneColumn($conn);
}

function phoneTaken($conn, $phone, $exceptId = 0) {
    $s = $conn->prepare("SELECT id FROM users WHERE phone = :p AND id <> :id LIMIT 1");
    $s->execute([':p' => $phone, ':id' => $exceptId]);
    return (bool)$s->fetchColumn();
}

if ($_SERVER['REQUEST_METHOD'] === 'POST' && $conn) {
    if (!hash_equals($_SESSION['csrf_token'], $_POST['csrf_token'] ?? '')) {
        $message = 'Session expired. Reload the page and try again.';
        $isError = true;
    } else {
        $action = $_POST['action'] ?? '';
        try {
            if ($action === 'set_phone') {
                $id = intval($_POST['id'] ?? 0);
                $raw = trim($_POST['phone'] ?? '');
                $phone = $raw === '' ? null : PhoneAuthHelper::normalizePhone($raw);
                if ($raw !== '' && !$phone) {
                    throw new InvalidArgumentException('Enter a valid mobile number (10 digits or +country code).');
                }
                if ($phone && phoneTaken($conn, $phone, $id)) {
                    throw new InvalidArgumentException("$phone is already linked to another account.");
                }
                $conn->prepare("UPDATE users SET phone = :p WHERE id = :id AND role = 'consultant'")
                     ->execute([':p' => $phone, ':id' => $id]);
                $message = $phone ? "Linked $phone. The consultant can now sign in with OTP." : 'Phone number removed.';
            } elseif ($action === 'add') {
                $name = trim($_POST['name'] ?? '');
                $title = trim($_POST['title'] ?? '');
                $category = trim($_POST['category'] ?? '');
                $rate = floatval($_POST['hourly_rate'] ?? 0);
                $phone = PhoneAuthHelper::normalizePhone($_POST['phone'] ?? '');
                if ($name === '' || !$phone || $rate <= 0) {
                    throw new InvalidArgumentException('Name, a valid mobile number and an hourly rate are required.');
                }
                if (phoneTaken($conn, $phone)) {
                    throw new InvalidArgumentException("$phone is already linked to another account.");
                }
                $conn->prepare("
                    INSERT INTO users (name, email, password_hash, role, title, category, bio, hourly_rate, rating, reviews_count, is_online, phone)
                    VALUES (:n, :e, :h, 'consultant', :t, :c, '', :r, 0, 0, 0, :p)
                ")->execute([
                    ':n' => $name,
                    ':e' => 'c' . ltrim($phone, '+') . '@consultant.clarity.app',
                    ':h' => password_hash(bin2hex(random_bytes(32)), PASSWORD_BCRYPT),
                    ':t' => $title,
                    ':c' => $category,
                    ':r' => $rate,
                    ':p' => $phone,
                ]);
                $message = "Added $name. They can sign in to the consultant app with $phone.";
            }
        } catch (InvalidArgumentException $e) {
            $message = $e->getMessage();
            $isError = true;
        } catch (PDOException $e) {
            $message = 'Database error: ' . $e->getMessage();
            $isError = true;
        }
    }
}

$consultants = $conn
    ? $conn->query("SELECT id, name, title, category, hourly_rate, phone, is_online FROM users WHERE role = 'consultant' ORDER BY name")->fetchAll()
    : [];
$csrf = htmlspecialchars($_SESSION['csrf_token']);
$input = 'px-3 py-2 rounded-lg border border-slate-200 text-sm focus:outline-none focus:ring-2 focus:ring-indigo-500';
?>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Clarity • Consultants</title>
    <script src="https://cdn.tailwindcss.com"></script>
</head>
<body class="bg-slate-50 min-h-screen">
<div class="max-w-4xl mx-auto px-4 py-10">
    <a href="index.php" class="text-xs font-bold text-indigo-600 hover:underline">&larr; Back to dashboard</a>
    <h1 class="mt-4 font-black text-slate-900 text-2xl">Consultants</h1>
    <p class="text-sm text-slate-500 mt-1">Consultants sign in to the consultant app with the mobile number linked here (OTP by SMS).</p>

    <?php if ($message): ?>
        <div class="mt-5 p-3 rounded-xl text-sm font-semibold <?= $isError ? 'bg-red-50 text-red-700 border border-red-200' : 'bg-emerald-50 text-emerald-700 border border-emerald-200' ?>">
            <?= htmlspecialchars($message) ?>
        </div>
    <?php endif; ?>

    <div class="mt-6 bg-white border border-slate-200 rounded-2xl overflow-hidden shadow-sm">
        <table class="w-full text-sm">
            <thead class="bg-slate-50 text-xs uppercase text-slate-500">
                <tr><th class="text-left px-4 py-3">Consultant</th><th class="text-left px-4 py-3">Rate</th><th class="text-left px-4 py-3">Mobile number (sign-in)</th></tr>
            </thead>
            <tbody>
            <?php foreach ($consultants as $c): ?>
                <tr class="border-t border-slate-100">
                    <td class="px-4 py-3">
                        <div class="font-semibold text-slate-900"><?= htmlspecialchars($c['name']) ?></div>
                        <div class="text-xs text-slate-500"><?= htmlspecialchars(trim(($c['title'] ?? '') . ' · ' . ($c['category'] ?? ''), ' ·')) ?></div>
                    </td>
                    <td class="px-4 py-3 text-slate-700">₹<?= number_format((float)$c['hourly_rate'], 0) ?>/hr</td>
                    <td class="px-4 py-3">
                        <form method="post" class="flex gap-2 items-center">
                            <input type="hidden" name="csrf_token" value="<?= $csrf ?>">
                            <input type="hidden" name="action" value="set_phone">
                            <input type="hidden" name="id" value="<?= intval($c['id']) ?>">
                            <input name="phone" value="<?= htmlspecialchars($c['phone'] ?? '') ?>" placeholder="Not linked" class="<?= $input ?> w-44">
                            <button class="px-3 py-2 rounded-lg bg-indigo-600 hover:bg-indigo-700 text-white text-xs font-bold">Save</button>
                        </form>
                    </td>
                </tr>
            <?php endforeach; ?>
            <?php if (!$consultants): ?>
                <tr><td colspan="3" class="px-4 py-6 text-center text-slate-500">No consultants yet.</td></tr>
            <?php endif; ?>
            </tbody>
        </table>
    </div>

    <div class="mt-8 bg-white border border-slate-200 rounded-2xl p-6 shadow-sm">
        <h2 class="font-bold text-slate-900">Add a consultant</h2>
        <form method="post" class="mt-4 grid grid-cols-1 md:grid-cols-2 gap-3">
            <input type="hidden" name="csrf_token" value="<?= $csrf ?>">
            <input type="hidden" name="action" value="add">
            <input name="name" required placeholder="Full name" class="<?= $input ?>">
            <input name="phone" required placeholder="Mobile number, e.g. 9876543210" class="<?= $input ?>">
            <input name="title" placeholder="Title, e.g. Senior Tax Advisor" class="<?= $input ?>">
            <select name="category" class="<?= $input ?>">
                <?php foreach (['Technology', 'Healthcare', 'Legal', 'Finance', 'Career', 'Business'] as $cat): ?>
                    <option><?= $cat ?></option>
                <?php endforeach; ?>
            </select>
            <input name="hourly_rate" type="number" min="1" step="1" required placeholder="Hourly rate (₹)" class="<?= $input ?>">
            <button class="px-4 py-2 rounded-lg bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-bold">Add consultant</button>
        </form>
    </div>
</div>
</body>
</html>
