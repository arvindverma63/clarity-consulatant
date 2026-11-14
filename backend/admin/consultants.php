<?php
/**
 * Admin: consultants. Link the mobile number used for OTP sign-in in the consultant app,
 * and add new consultants.
 */

require __DIR__ . '/_layout.php';
require_once __DIR__ . '/../helpers/phone_auth_helper.php';
require_once __DIR__ . '/../helpers/google_auth_helper.php';
PhoneAuthHelper::ensurePhoneColumn($conn);
GoogleAuthHelper::ensureColumn($conn);

function phoneTaken($conn, $phone, $exceptId = 0) {
    $s = $conn->prepare("SELECT id FROM users WHERE phone = :p AND id <> :id LIMIT 1");
    $s->execute([':p' => $phone, ':id' => $exceptId]);
    return (bool)$s->fetchColumn();
}

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    require_post_csrf();
    $action = $_POST['action'] ?? '';
    try {
        if ($action === 'set_phone') {
            $id = intval($_POST['id'] ?? 0);
            $raw = trim($_POST['phone'] ?? '');
            $phone = $raw === '' ? null : PhoneAuthHelper::normalizePhone($raw);
            if ($raw !== '' && !$phone) throw new InvalidArgumentException('Enter a valid mobile number (10 digits or +country code).');
            if ($phone && phoneTaken($conn, $phone, $id)) throw new InvalidArgumentException("$phone is already linked to another account.");
            $conn->prepare("UPDATE users SET phone = :p WHERE id = :id AND role = 'consultant'")->execute([':p' => $phone, ':id' => $id]);
            flash($phone ? "Linked $phone. The consultant can now sign in with OTP." : 'Sign-in number removed.');
        } elseif ($action === 'set_google') {
            $id = intval($_POST['id'] ?? 0);
            $gmail = strtolower(trim($_POST['google_email'] ?? ''));
            if ($gmail !== '' && !filter_var($gmail, FILTER_VALIDATE_EMAIL)) throw new InvalidArgumentException('Enter a valid Google email address.');
            if ($gmail !== '') {
                $s = $conn->prepare("SELECT id FROM users WHERE (LOWER(google_email) = :g1 OR LOWER(email) = :g2) AND id <> :id LIMIT 1");
                $s->execute([':g1' => $gmail, ':g2' => $gmail, ':id' => $id]);
                if ($s->fetchColumn()) throw new InvalidArgumentException("$gmail is already used by another account.");
            }
            $conn->prepare("UPDATE users SET google_email = :g WHERE id = :id AND role = 'consultant'")
                 ->execute([':g' => $gmail !== '' ? $gmail : null, ':id' => $id]);
            flash($gmail !== '' ? "Linked $gmail. The consultant can now sign in with Google." : 'Google sign-in removed.');
        } elseif ($action === 'add') {
            $name = trim($_POST['name'] ?? '');
            $title = trim($_POST['title'] ?? '');
            $category = trim($_POST['category'] ?? '');
            $rate = floatval($_POST['hourly_rate'] ?? 0);
            $phone = PhoneAuthHelper::normalizePhone($_POST['phone'] ?? '');
            if ($name === '' || !$phone || $rate <= 0) throw new InvalidArgumentException('Name, a valid mobile number and an hourly rate are required.');
            if (phoneTaken($conn, $phone)) throw new InvalidArgumentException("$phone is already linked to another account.");
            $conn->prepare("
                INSERT INTO users (name, email, password_hash, role, title, category, bio, hourly_rate, rating, reviews_count, is_online, phone)
                VALUES (:n, :e, :h, 'consultant', :t, :c, '', :r, 0, 0, 0, :p)
            ")->execute([
                ':n' => $name, ':e' => 'c' . ltrim($phone, '+') . '@consultant.clarity.app',
                ':h' => password_hash(bin2hex(random_bytes(32)), PASSWORD_BCRYPT),
                ':t' => $title, ':c' => $category, ':r' => $rate, ':p' => $phone,
            ]);
            flash("Added $name. They can sign in to the consultant app with $phone.");
        }
    } catch (InvalidArgumentException $e) {
        flash($e->getMessage(), 'error');
    } catch (PDOException $e) {
        flash('Database error: ' . $e->getMessage(), 'error');
    }
    redirect_back('consultants.php');
}

$search = trim($_GET['q'] ?? '');
[$limit, $offset, $page] = paginate(25);
$where = "WHERE u.role = 'consultant'";
$params = [];
if ($search !== '') {
    $where .= " AND (u.name LIKE :s1 OR u.title LIKE :s2 OR u.phone LIKE :s3 OR u.google_email LIKE :s4)";
    foreach (['s1', 's2', 's3', 's4'] as $k) $params[":$k"] = "%$search%";
}
$count = $conn->prepare("SELECT COUNT(*) FROM users u $where");
$count->execute($params);
$total = (int)$count->fetchColumn();

$stmt = $conn->prepare("
    SELECT u.id, u.name, u.title, u.category, u.hourly_rate, u.phone, u.google_email, u.is_online, u.avatar, u.rating, u.reviews_count,
           (SELECT COALESCE(SUM(cs.total_cost),0) FROM call_sessions cs WHERE cs.receiver_id = u.id AND cs.status = 'ended') AS earned,
           (SELECT COUNT(*) FROM call_sessions cs WHERE cs.receiver_id = u.id AND cs.status = 'ended' AND cs.duration_seconds > 0) AS calls
    FROM users u $where ORDER BY u.is_online DESC, u.name LIMIT $limit OFFSET $offset");
$stmt->execute($params);
$consultants = $stmt->fetchAll();

$all = (int)$conn->query("SELECT COUNT(*) FROM users WHERE role = 'consultant'")->fetchColumn();
$linked = (int)$conn->query("SELECT COUNT(*) FROM users WHERE role = 'consultant' AND ((phone IS NOT NULL AND phone <> '') OR (google_email IS NOT NULL AND google_email <> ''))")->fetchColumn();
$inputCls = 'px-3 py-2 rounded-lg border border-slate-200 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500';

admin_header('Consultants', 'consultants', $linked . ' of ' . $all . ' can sign in to the Expert app');
?>

<?php card_open('', '', false); ?>
<form class="flex flex-wrap items-center gap-2 px-5 py-4 border-b border-slate-100">
    <input name="q" value="<?= e($search) ?>" placeholder="Search name, title, number or Gmail" class="flex-1 min-w-[200px] px-3 py-2 rounded-lg border border-slate-200 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500">
    <button class="px-4 py-2 rounded-lg bg-brand-600 text-white text-sm font-medium hover:bg-brand-700">Search</button>
</form>
<div class="overflow-x-auto">
<table class="w-full text-sm">
    <thead class="text-xs uppercase text-slate-500 bg-slate-50">
        <tr>
            <th class="text-left font-medium px-5 py-3">Consultant</th>
            <th class="text-left font-medium px-5 py-3">Rate</th>
            <th class="text-left font-medium px-5 py-3">Calls</th>
            <th class="text-left font-medium px-5 py-3">Earned</th>
            <th class="text-left font-medium px-5 py-3">Status</th>
            <th class="text-left font-medium px-5 py-3">Sign-in Gmail</th>
            <th class="text-left font-medium px-5 py-3">Sign-in number</th>
        </tr>
    </thead>
    <tbody>
    <?php foreach ($consultants as $c): ?>
        <tr class="table-row border-t border-slate-100">
            <td class="px-5 py-3">
                <a href="user.php?id=<?= intval($c['id']) ?>" class="flex items-center gap-3">
                    <?= avatar_html($c['name'], $c['avatar'], 36) ?>
                    <div class="min-w-0"><div class="font-medium text-slate-900 hover:text-brand-700"><?= e($c['name']) ?></div>
                        <div class="text-xs text-slate-500 truncate"><?= e(trim(($c['title'] ?? '') . ' · ' . ($c['category'] ?? ''), ' ·')) ?></div></div>
                </a>
            </td>
            <td class="px-5 py-3">₹<?= number_format((float)$c['hourly_rate'], 0) ?>/hr</td>
            <td class="px-5 py-3"><?= intval($c['calls']) ?></td>
            <td class="px-5 py-3"><?= money($c['earned']) ?></td>
            <td class="px-5 py-3"><?= $c['is_online'] ? badge('Online', 'green') : badge('Away', 'slate') ?></td>
            <td class="px-5 py-3">
                <form method="post" class="flex gap-2 items-center">
                    <?= csrf_field() ?>
                    <input type="hidden" name="return_to" value="<?= e(current_page()) ?>">
                    <input type="hidden" name="action" value="set_google">
                    <input type="hidden" name="id" value="<?= intval($c['id']) ?>">
                    <input name="google_email" type="email" value="<?= e($c['google_email'] ?? '') ?>" placeholder="name@gmail.com" class="<?= $inputCls ?> w-52">
                    <button class="px-3 py-2 rounded-lg bg-brand-600 hover:bg-brand-700 text-white text-xs font-semibold">Save</button>
                </form>
            </td>
            <td class="px-5 py-3">
                <form method="post" class="flex gap-2 items-center">
                    <?= csrf_field() ?>
                    <input type="hidden" name="return_to" value="<?= e(current_page()) ?>">
                    <input type="hidden" name="action" value="set_phone">
                    <input type="hidden" name="id" value="<?= intval($c['id']) ?>">
                    <input name="phone" value="<?= e($c['phone'] ?? '') ?>" placeholder="Not linked" class="<?= $inputCls ?> w-40">
                    <button class="px-3 py-2 rounded-lg bg-brand-600 hover:bg-brand-700 text-white text-xs font-semibold">Save</button>
                </form>
            </td>
        </tr>
    <?php endforeach; ?>
    <?php if (!$consultants): ?>
        <tr><td colspan="7" class="px-5 py-10 text-center text-slate-500"><?= $search !== '' ? 'No consultants match your search.' : 'No consultants yet.' ?></td></tr>
    <?php endif; ?>
    </tbody>
</table>
</div>
<?= pager_html($page, $limit, $total, true) ?>
<?php card_close(); ?>

<div class="mt-6 max-w-3xl">
<?php card_open('Add a consultant'); ?>
    <form method="post" class="grid grid-cols-1 md:grid-cols-2 gap-3">
        <?= csrf_field() ?>
        <input type="hidden" name="action" value="add">
        <input name="name" required placeholder="Full name" class="<?= $inputCls ?>">
        <input name="phone" required placeholder="Mobile number, e.g. 9876543210" class="<?= $inputCls ?>">
        <input name="title" placeholder="Title, e.g. Senior Tax Advisor" class="<?= $inputCls ?>">
        <select name="category" class="<?= $inputCls ?>">
            <?php foreach (['Technology', 'Healthcare', 'Legal', 'Finance', 'Career', 'Business'] as $cat): ?>
                <option><?= $cat ?></option>
            <?php endforeach; ?>
        </select>
        <input name="hourly_rate" type="number" min="1" step="1" required placeholder="Hourly rate (₹)" class="<?= $inputCls ?>">
        <button class="px-4 py-2 rounded-lg bg-brand-600 hover:bg-brand-700 text-white text-sm font-semibold">Add consultant</button>
    </form>
    <p class="mt-3 text-xs text-slate-500">The consultant signs in to the Ank Talks Expert app with this number and can then add their photo and bio.</p>
<?php card_close(); ?>
</div>

<?php admin_footer();
