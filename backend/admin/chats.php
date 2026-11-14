<?php
/**
 * Admin: all client <-> consultant conversations (monitoring).
 */

require __DIR__ . '/_layout.php';
require_once __DIR__ . '/../helpers/chat_helper.php';

$db = new Database();
ChatHelper::ensureSchema($conn, $db->getDriver());

$search = trim($_GET['q'] ?? '');
$filter = $_GET['filter'] ?? 'all';
[$limit, $offset, $page] = paginate(25);

$where = [];
$params = [];
if ($search !== '') {
    $where[] = "(cl.name LIKE :s1 OR co.name LIKE :s2 OR cl.phone LIKE :s3 OR co.phone LIKE :s4)";
    foreach (['s1', 's2', 's3', 's4'] as $k) $params[":$k"] = "%$search%";
}
$userFilter = intval($_GET['user'] ?? 0);
if ($userFilter > 0) {
    $where[] = "(cc.client_id = :u1 OR cc.consultant_id = :u2)";
    $params[':u1'] = $userFilter;
    $params[':u2'] = $userFilter;
}
$filteredUser = $userFilter > 0 ? admin_user_name($conn, $userFilter) : null;
if ($filter === 'blocked') $where[] = "(cc.client_blocked = 1 OR cc.consultant_blocked = 1)";
if ($filter === 'unread') $where[] = "(cc.client_unread > 0 OR cc.consultant_unread > 0)";
$whereSql = $where ? 'WHERE ' . implode(' AND ', $where) : '';

$from = "FROM chat_conversations cc JOIN users cl ON cl.id = cc.client_id JOIN users co ON co.id = cc.consultant_id";
$count = $conn->prepare("SELECT COUNT(*) $from $whereSql");
$count->execute($params);
$total = (int)$count->fetchColumn();

$stmt = $conn->prepare("
    SELECT cc.*, cl.name AS client_name, cl.avatar AS client_avatar, cl.email AS client_email, cl.phone AS client_phone,
           co.name AS consultant_name, co.avatar AS consultant_avatar,
           (SELECT COUNT(*) FROM chat_messages m WHERE m.conversation_id = cc.id) AS message_count,
           (SELECT COUNT(*) FROM chat_messages m WHERE m.conversation_id = cc.id AND m.image_url IS NOT NULL) AS photo_count
    $from $whereSql
    ORDER BY cc.last_message_at IS NULL, cc.last_message_at DESC, cc.id DESC
    LIMIT $limit OFFSET $offset");
$stmt->execute($params);
$rows = $stmt->fetchAll();

$totals = [
    'messages' => (int)$conn->query("SELECT COUNT(*) FROM chat_messages")->fetchColumn(),
    'photos'   => (int)$conn->query("SELECT COUNT(*) FROM chat_messages WHERE image_url IS NOT NULL")->fetchColumn(),
    'blocked'  => (int)$conn->query("SELECT COUNT(*) FROM chat_conversations WHERE client_blocked = 1 OR consultant_blocked = 1")->fetchColumn(),
];

admin_header('Chats', 'chats', 'Messages between clients and consultants');
?>

<div class="grid grid-cols-2 lg:grid-cols-4 gap-4 mb-6">
    <?= stat_card('Conversations', number_format($total)) ?>
    <?= stat_card('Messages', number_format($totals['messages'])) ?>
    <?= stat_card('Photos shared', number_format($totals['photos'])) ?>
    <?= stat_card('Blocked chats', number_format($totals['blocked'])) ?>
</div>

<?php card_open('', '', false); ?>
<?= filter_chip_html($filteredUser, 'chats.php') ?>
<form class="flex flex-wrap items-center gap-2 px-5 py-4 border-b border-slate-100">
    <?php if ($userFilter > 0): ?><input type="hidden" name="user" value="<?= $userFilter ?>"><?php endif; ?>
    <input name="q" value="<?= e($search) ?>" placeholder="Search by name or phone" class="flex-1 min-w-[200px] px-3 py-2 rounded-lg border border-slate-200 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500">
    <select name="filter" class="px-3 py-2 rounded-lg border border-slate-200 text-sm">
        <option value="all" <?= $filter === 'all' ? 'selected' : '' ?>>All chats</option>
        <option value="unread" <?= $filter === 'unread' ? 'selected' : '' ?>>With unread messages</option>
        <option value="blocked" <?= $filter === 'blocked' ? 'selected' : '' ?>>Blocked</option>
    </select>
    <button class="px-4 py-2 rounded-lg bg-brand-600 text-white text-sm font-medium hover:bg-brand-700">Search</button>
</form>

<?php if (!$rows): ?>
    <p class="px-5 py-10 text-center text-sm text-slate-500">No conversations found.</p>
<?php else: ?>
<div class="overflow-x-auto">
<table class="w-full text-sm">
    <thead class="text-xs uppercase text-slate-500 bg-slate-50">
        <tr>
            <th class="text-left font-medium px-5 py-3">Client</th>
            <th class="text-left font-medium px-5 py-3">Consultant</th>
            <th class="text-left font-medium px-5 py-3">Last message</th>
            <th class="text-left font-medium px-5 py-3">Messages</th>
            <th class="text-left font-medium px-5 py-3">Status</th>
            <th class="px-5 py-3"></th>
        </tr>
    </thead>
    <tbody>
    <?php foreach ($rows as $r):
        $blockedBy = [];
        if ($r['client_blocked']) $blockedBy[] = 'client';
        if ($r['consultant_blocked']) $blockedBy[] = 'consultant'; ?>
        <tr class="table-row border-t border-slate-100 cursor-pointer" onclick="location.href='chat.php?id=<?= intval($r['id']) ?>'">
            <td class="px-5 py-3">
                <div class="flex items-center gap-3">
                    <?= avatar_html($r['client_name'], $r['client_avatar'], 32) ?>
                    <div class="min-w-0"><div class="font-medium text-slate-900 truncate"><?= e($r['client_name']) ?></div>
                        <div class="text-xs text-slate-500 truncate"><?= e(contact_label(['email' => $r['client_email'], 'phone' => $r['client_phone']])) ?></div></div>
                </div>
            </td>
            <td class="px-5 py-3">
                <div class="flex items-center gap-3"><?= avatar_html($r['consultant_name'], $r['consultant_avatar'], 32) ?><span class="font-medium text-slate-900"><?= e($r['consultant_name']) ?></span></div>
            </td>
            <td class="px-5 py-3 max-w-xs">
                <div class="truncate text-slate-700"><?= e($r['last_message'] ?: '—') ?></div>
                <div class="text-xs text-slate-400"><?= e(fmt_time($r['last_message_at'])) ?></div>
            </td>
            <td class="px-5 py-3 text-slate-700"><?= intval($r['message_count']) ?><?= $r['photo_count'] ? ' <span class="text-xs text-slate-400">(' . intval($r['photo_count']) . ' photos)</span>' : '' ?></td>
            <td class="px-5 py-3">
                <?php if ($blockedBy): ?>
                    <?= badge('Blocked by ' . implode(' & ', $blockedBy), 'red') ?>
                <?php elseif ($r['client_unread'] || $r['consultant_unread']): ?>
                    <?= badge(($r['client_unread'] + $r['consultant_unread']) . ' unread', 'amber') ?>
                <?php else: ?>
                    <?= badge('Active', 'green') ?>
                <?php endif; ?>
            </td>
            <td class="px-5 py-3 text-right"><a href="chat.php?id=<?= intval($r['id']) ?>" class="text-brand-600 font-medium">Open</a></td>
        </tr>
    <?php endforeach; ?>
    </tbody>
</table>
</div>
<?php endif; ?>
<?= pager_html($page, $limit, $total, true) ?>
<?php card_close(); ?>

<?php admin_footer();
