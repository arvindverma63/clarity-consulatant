<?php
/**
 * Admin: text messages exchanged during calls (call_messages), grouped by call.
 */

require __DIR__ . '/_layout.php';

$room = trim($_GET['room'] ?? '');

if ($room !== '') {
    // ---- One call's messages ----
    $call = $conn->prepare("
        SELECT cs.*, c.name AS caller_name, r.name AS receiver_name
        FROM call_sessions cs LEFT JOIN users c ON c.id = cs.caller_id LEFT JOIN users r ON r.id = cs.receiver_id
        WHERE cs.room_id = :r LIMIT 1");
    $call->execute([':r' => $room]);
    $c = $call->fetch();

    [$limit, $offset, $page] = paginate(100);
    $countMsgs = $conn->prepare("SELECT COUNT(*) FROM call_messages WHERE room_id = :r");
    $countMsgs->execute([':r' => $room]);
    $total = (int)$countMsgs->fetchColumn();
    $msgs = $conn->prepare("SELECT * FROM call_messages WHERE room_id = :r ORDER BY created_at ASC, id ASC LIMIT $limit OFFSET $offset");
    $msgs->execute([':r' => $room]);
    $messages = $msgs->fetchAll();

    $title = $c ? ($c['caller_name'] . ' → ' . $c['receiver_name']) : 'Call messages';
    admin_header($title, 'transcripts', number_format($total) . ' messages' . ($c ? ' · ' . fmt_time($c['created_at']) : ''),
        '<a href="transcripts.php" class="px-3 py-2 rounded-lg border border-slate-200 text-sm text-slate-600 hover:bg-slate-50">All calls</a>');
    ?>
    <div class="max-w-3xl">
    <?php card_open('Messages', $c ? call_status_badge($c['status']) . ' ' . badge($c['call_type'] === 'audio' ? 'Voice' : 'Video') : '', false); ?>
        <div class="px-4 py-5 space-y-3 bg-slate-50">
        <?php if (!$messages): ?><p class="text-center text-sm text-slate-500 py-6">No messages.</p><?php endif; ?>
        <?php foreach ($messages as $m): $isClient = $m['sender_role'] === 'client'; ?>
            <div class="flex <?= $isClient ? 'justify-start' : 'justify-end' ?>">
                <div class="max-w-[75%]">
                    <div class="text-[11px] text-slate-400 mb-1 <?= $isClient ? '' : 'text-right' ?>"><?= e($m['sender_name'] ?: ucfirst($m['sender_role'])) ?> · <?= e(fmt_time($m['created_at'], 'h:i A')) ?></div>
                    <div class="rounded-2xl px-4 py-2.5 text-sm whitespace-pre-wrap break-words <?= $isClient ? 'bg-white border border-slate-200' : 'bg-brand-600 text-white' ?>"><?= e($m['message']) ?></div>
                </div>
            </div>
        <?php endforeach; ?>
        </div>
        <?= pager_html($page, $limit, $total, true) ?>
    <?php card_close(); ?>
    </div>
    <?php
    admin_footer();
    exit;
}

// ---- List of calls that have messages ----
$search = trim($_GET['q'] ?? '');
[$limit, $offset, $page] = paginate(25);
$params = [];
$where = '';
if ($search !== '') {
    $where = "WHERE cm.message LIKE :s1 OR cm.sender_name LIKE :s2 OR cm.room_id LIKE :s3";
    foreach (['s1', 's2', 's3'] as $k) $params[":$k"] = "%$search%";
}
$count = $conn->prepare("SELECT COUNT(DISTINCT cm.room_id) FROM call_messages cm $where");
$count->execute($params);
$total = (int)$count->fetchColumn();
$stmt = $conn->prepare("
    SELECT cm.room_id, COUNT(*) AS message_count, MAX(cm.created_at) AS last_at,
           MAX(cs.call_type) AS call_type, MAX(c.name) AS caller_name, MAX(r.name) AS receiver_name,
           (SELECT x.message FROM call_messages x WHERE x.room_id = cm.room_id ORDER BY x.id DESC LIMIT 1) AS snippet
    FROM call_messages cm
    LEFT JOIN call_sessions cs ON cs.room_id = cm.room_id
    LEFT JOIN users c ON c.id = cs.caller_id LEFT JOIN users r ON r.id = cs.receiver_id
    $where GROUP BY cm.room_id ORDER BY last_at DESC LIMIT $limit OFFSET $offset");
$stmt->execute($params);
$rows = $stmt->fetchAll();

admin_header('In-call messages', 'transcripts', 'Text messages sent during calls');
?>

<?php card_open('', '', false); ?>
<form class="flex flex-wrap items-center gap-2 px-5 py-4 border-b border-slate-100">
    <input name="q" value="<?= e($search) ?>" placeholder="Search message text or name" class="flex-1 min-w-[200px] px-3 py-2 rounded-lg border border-slate-200 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500">
    <button class="px-4 py-2 rounded-lg bg-brand-600 text-white text-sm font-medium hover:bg-brand-700">Search</button>
</form>
<?php if (!$rows): ?>
    <p class="px-5 py-10 text-center text-sm text-slate-500">No in-call messages found.</p>
<?php else: foreach ($rows as $r): ?>
    <a href="?room=<?= e(urlencode($r['room_id'])) ?>" class="flex items-center gap-4 px-5 py-3 border-t border-slate-100 first:border-t-0 hover:bg-slate-50">
        <div class="min-w-0 flex-1">
            <div class="text-sm font-medium text-slate-900"><?= e(($r['caller_name'] ?: 'Client') . ' → ' . ($r['receiver_name'] ?: 'Consultant')) ?></div>
            <div class="text-xs text-slate-500 truncate"><?= e($r['snippet']) ?></div>
        </div>
        <div class="text-right shrink-0">
            <?= badge(intval($r['message_count']) . ' messages', 'slate') ?>
            <div class="text-xs text-slate-400 mt-1"><?= e(fmt_time($r['last_at'])) ?></div>
        </div>
    </a>
<?php endforeach; endif; ?>
<?= pager_html($page, $limit, $total, true) ?>
<?php card_close(); ?>

<?php admin_footer();
