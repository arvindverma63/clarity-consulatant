<?php
/**
 * Admin: users (clients and consultants).
 */

require __DIR__ . '/_layout.php';
require_once __DIR__ . '/../helpers/phone_auth_helper.php';
PhoneAuthHelper::ensurePhoneColumn($conn);

// ---- Actions ---------------------------------------------------------------
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    require_post_csrf();
    $uid = intval($_POST['user_id'] ?? 0);
    $target = $conn->prepare("SELECT id, name, role FROM users WHERE id = :id");
    $target->execute([':id' => $uid]);
    $u = $target->fetch();

    if (!$u || $u['role'] === 'admin') {
        flash('That user cannot be changed here.', 'error');
    } elseif (($_POST['action'] ?? '') === 'set_online') {
        $on = intval($_POST['online'] ?? 0) ? 1 : 0;
        $conn->prepare("UPDATE users SET is_online = :o WHERE id = :id")->execute([':o' => $on, ':id' => $uid]);
        flash($u['name'] . ' is now ' . ($on ? 'available' : 'away') . '.');
    } elseif (($_POST['action'] ?? '') === 'delete') {
        $conn->beginTransaction();
        try {
            try {
                $convIds = $conn->prepare("SELECT id FROM chat_conversations WHERE client_id = :a OR consultant_id = :b");
                $convIds->execute([':a' => $uid, ':b' => $uid]);
                foreach ($convIds->fetchAll(PDO::FETCH_COLUMN) as $cid) {
                    $conn->prepare("DELETE FROM chat_messages WHERE conversation_id = :c")->execute([':c' => $cid]);
                    $conn->prepare("DELETE FROM chat_conversations WHERE id = :c")->execute([':c' => $cid]);
                }
            } catch (PDOException $e) {
                // chat tables not created yet
            }
            $conn->prepare("DELETE FROM users WHERE id = :id")->execute([':id' => $uid]);
            $conn->commit();
            flash($u['name'] . ' was deleted, with their chats. Payment records are kept.');
        } catch (PDOException $e) {
            $conn->rollBack();
            flash('Could not delete user: ' . $e->getMessage(), 'error');
        }
    }
    redirect_back('users.php');
}

// ---- List ------------------------------------------------------------------
$search = trim($_GET['q'] ?? '');
$role = $_GET['role'] ?? 'all';
$status = $_GET['status'] ?? 'all';
[$limit, $offset, $page] = paginate(25);

$where = ["u.role IN ('client','consultant')"];
$params = [];
if ($search !== '') {
    $where[] = "(u.name LIKE :s1 OR u.email LIKE :s2 OR u.phone LIKE :s3)";
    foreach (['s1', 's2', 's3'] as $k) $params[":$k"] = "%$search%";
}
if (in_array($role, ['client', 'consultant'], true)) {
    $where[] = "u.role = :role";
    $params[':role'] = $role;
}
if ($status === 'online') $where[] = "u.is_online = 1";
if ($status === 'guests') $where[] = "u.email LIKE '%@guest.clarity.app'";
$whereSql = 'WHERE ' . implode(' AND ', $where);

$count = $conn->prepare("SELECT COUNT(*) FROM users u $whereSql");
$count->execute($params);
$total = (int)$count->fetchColumn();

$stmt = $conn->prepare("
    SELECT u.id, u.name, u.email, u.phone, u.role, u.avatar, u.title, u.is_online, u.created_at, u.hourly_rate,
           COALESCE(u.wallet_balance, 0) AS wallet_balance, COALESCE(u.available_minutes, 0) AS available_minutes,
           (SELECT COUNT(*) FROM call_sessions cs WHERE (cs.caller_id = u.id OR cs.receiver_id = u.id) AND cs.status = 'ended' AND cs.duration_seconds > 0) AS calls
    FROM users u $whereSql
    ORDER BY u.id DESC LIMIT $limit OFFSET $offset");
$stmt->execute($params);
$users = $stmt->fetchAll();

admin_header('Users', 'users', number_format($total) . ' matching');
?>

<?php card_open('', '', false); ?>
<form class="flex flex-wrap items-center gap-2 px-5 py-4 border-b border-slate-100">
    <input name="q" value="<?= e($search) ?>" placeholder="Search name, phone or email" class="flex-1 min-w-[200px] px-3 py-2 rounded-lg border border-slate-200 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500">
    <select name="role" class="px-3 py-2 rounded-lg border border-slate-200 text-sm">
        <option value="all">All roles</option>
        <option value="client" <?= $role === 'client' ? 'selected' : '' ?>>Clients</option>
        <option value="consultant" <?= $role === 'consultant' ? 'selected' : '' ?>>Consultants</option>
    </select>
    <select name="status" class="px-3 py-2 rounded-lg border border-slate-200 text-sm">
        <option value="all">Any status</option>
        <option value="online" <?= $status === 'online' ? 'selected' : '' ?>>Online</option>
        <option value="guests" <?= $status === 'guests' ? 'selected' : '' ?>>Guests</option>
    </select>
    <button class="px-4 py-2 rounded-lg bg-brand-600 text-white text-sm font-medium hover:bg-brand-700">Search</button>
</form>

<?php if (!$users): ?>
    <p class="px-5 py-10 text-center text-sm text-slate-500">No users found.</p>
<?php else: ?>
<div class="overflow-x-auto">
<table class="w-full text-sm">
    <thead class="text-xs uppercase text-slate-500 bg-slate-50">
        <tr>
            <th class="text-left font-medium px-5 py-3">User</th>
            <th class="text-left font-medium px-5 py-3">Role</th>
            <th class="text-left font-medium px-5 py-3">Wallet</th>
            <th class="text-left font-medium px-5 py-3">Calls</th>
            <th class="text-left font-medium px-5 py-3">Joined</th>
            <th class="text-left font-medium px-5 py-3">Status</th>
            <th class="px-5 py-3"></th>
        </tr>
    </thead>
    <tbody>
    <?php foreach ($users as $u): ?>
        <tr class="table-row border-t border-slate-100">
            <td class="px-5 py-3">
                <a href="user.php?id=<?= intval($u['id']) ?>" class="flex items-center gap-3">
                    <?= avatar_html($u['name'], $u['avatar'], 36) ?>
                    <div class="min-w-0"><div class="font-medium text-slate-900 truncate hover:text-brand-700"><?= e($u['name']) ?></div>
                        <div class="text-xs text-slate-500 truncate"><?= e(contact_label($u)) ?></div></div>
                </a>
            </td>
            <td class="px-5 py-3"><?= role_badge($u['role']) ?></td>
            <td class="px-5 py-3 text-slate-700">
                <?php if ($u['role'] === 'client'): ?><?= intval($u['available_minutes']) ?> min<div class="text-xs text-slate-400"><?= money($u['wallet_balance']) ?></div>
                <?php else: ?>₹<?= number_format((float)$u['hourly_rate'], 0) ?>/hr<?php endif; ?>
            </td>
            <td class="px-5 py-3 text-slate-700"><?= intval($u['calls']) ?></td>
            <td class="px-5 py-3 text-slate-500 text-xs"><?= e(fmt_time($u['created_at'], 'd M Y')) ?></td>
            <td class="px-5 py-3"><?= $u['is_online'] ? badge('Online', 'green') : badge('Offline', 'slate') ?></td>
            <td class="px-5 py-3">
                <div class="flex items-center justify-end gap-2">
                    <?php if ($u['role'] === 'consultant'): ?>
                    <form method="post">
                        <?= csrf_field() ?>
                        <input type="hidden" name="action" value="set_online">
                        <input type="hidden" name="user_id" value="<?= intval($u['id']) ?>">
                        <input type="hidden" name="online" value="<?= $u['is_online'] ? 0 : 1 ?>">
                        <input type="hidden" name="return_to" value="<?= e(current_page()) ?>">
                        <button class="px-2.5 py-1.5 rounded-lg border border-slate-200 text-xs text-slate-600 hover:bg-slate-50"><?= $u['is_online'] ? 'Set away' : 'Set online' ?></button>
                    </form>
                    <?php endif; ?>
                    <a href="user.php?id=<?= intval($u['id']) ?>" class="px-2.5 py-1.5 rounded-lg border border-slate-200 text-xs text-slate-600 hover:bg-slate-50">View</a>
                </div>
            </td>
        </tr>
    <?php endforeach; ?>
    </tbody>
</table>
</div>
<?php endif; ?>
<?= pager_html($page, $limit, $total, true) ?>
<?php card_close(); ?>

<?php admin_footer();
