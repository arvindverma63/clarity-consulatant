<?php
/**
 * Admin: live calls and call history.
 */

require __DIR__ . '/_layout.php';

// ---- Terminate a live call ---------------------------------------------------
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    require_post_csrf();
    if (($_POST['action'] ?? '') === 'terminate') {
        $room = trim($_POST['room_id'] ?? '');
        $stmt = $conn->prepare("
            UPDATE call_sessions
            SET status = 'ended', end_time = UTC_TIMESTAMP(),
                duration_seconds = CASE WHEN start_time IS NOT NULL THEN GREATEST(0, TIMESTAMPDIFF(SECOND, start_time, UTC_TIMESTAMP())) ELSE 0 END
            WHERE room_id = :r AND status IN ('ringing','accepted')");
        $stmt->execute([':r' => $room]);
        flash($stmt->rowCount() ? 'Call ended.' : 'That call had already ended.', $stmt->rowCount() ? 'success' : 'error');
    }
    redirect_back('calls.php');
}

// ---- Filters -------------------------------------------------------------------
$search = trim($_GET['q'] ?? '');
$status = $_GET['status'] ?? 'all';
$type = $_GET['type'] ?? 'all';
[$limit, $offset, $page] = paginate(30);

$where = [];
$params = [];
if ($search !== '') {
    $where[] = "(c.name LIKE :s1 OR r.name LIKE :s2 OR cs.room_id LIKE :s3)";
    foreach (['s1', 's2', 's3'] as $k) $params[":$k"] = "%$search%";
}
if (in_array($status, ['ended', 'missed', 'rejected', 'ringing', 'accepted'], true)) {
    $where[] = "cs.status = :st";
    $params[':st'] = $status;
}
if (in_array($type, ['video', 'audio'], true)) {
    $where[] = "cs.call_type = :ty";
    $params[':ty'] = $type;
}
$userFilter = intval($_GET['user'] ?? 0);
if ($userFilter > 0) {
    $where[] = "(cs.caller_id = :u1 OR cs.receiver_id = :u2)";
    $params[':u1'] = $userFilter;
    $params[':u2'] = $userFilter;
}
$filteredUser = $userFilter > 0 ? admin_user_name($conn, $userFilter) : null;
$whereSql = $where ? 'WHERE ' . implode(' AND ', $where) : '';
$from = "FROM call_sessions cs LEFT JOIN users c ON c.id = cs.caller_id LEFT JOIN users r ON r.id = cs.receiver_id";

$count = $conn->prepare("SELECT COUNT(*) $from $whereSql");
$count->execute($params);
$total = (int)$count->fetchColumn();

$stmt = $conn->prepare("
    SELECT cs.*, c.name AS caller_name, c.avatar AS caller_avatar, r.name AS receiver_name, r.avatar AS receiver_avatar,
           (SELECT COUNT(*) FROM call_messages m WHERE m.room_id = cs.room_id) AS note_count
    $from $whereSql ORDER BY cs.id DESC LIMIT $limit OFFSET $offset");
$stmt->execute($params);
$calls = $stmt->fetchAll();

// ── XLS export ────────────────────────────────────────────────────────────
if (($_GET['export'] ?? '') === 'xls') {
    $all = $conn->prepare("SELECT cs.*, c.name AS caller_name, r.name AS receiver_name $from $whereSql ORDER BY cs.id DESC");
    $all->execute($params);
    xls_export(
        'calls-' . date('Y-m-d') . '.xls',
        ['#', 'Room ID', 'Caller', 'Receiver', 'Type', 'Status', 'Duration', 'Amount (₹)', 'Started at', 'Ended at'],
        $all->fetchAll(),
        fn($c) => [
            $c['id'],
            $c['room_id'],
            $c['caller_name'] ?? 'Deleted user',
            $c['receiver_name'] ?? 'Deleted user',
            ucfirst($c['call_type'] ?? ''),
            $c['status'],
            duration($c['duration_seconds']),
            number_format((float)$c['total_cost'], 2),
            fmt_time($c['start_time'] ?: $c['created_at']),
            fmt_time($c['end_time']),
        ]
    );
}

$summary = $conn->query("
    SELECT COUNT(*) AS total,
           SUM(CASE WHEN status = 'ended' AND duration_seconds > 0 THEN 1 ELSE 0 END) AS completed,
           SUM(CASE WHEN status IN ('missed','rejected') THEN 1 ELSE 0 END) AS missed,
           SUM(CASE WHEN status IN ('ringing','accepted') THEN 1 ELSE 0 END) AS live,
           COALESCE(SUM(duration_seconds), 0) AS seconds, COALESCE(SUM(total_cost), 0) AS value
    FROM call_sessions")->fetch();

admin_header('Calls', 'calls', 'Voice and video consultations');
?>

<div class="grid grid-cols-2 lg:grid-cols-4 gap-4 mb-6">
    <?= stat_card('Live now', number_format((int)$summary['live'])) ?>
    <?= stat_card('Completed', number_format((int)$summary['completed']), number_format(round($summary['seconds'] / 60)) . ' minutes') ?>
    <?= stat_card('Missed / declined', number_format((int)$summary['missed'])) ?>
    <?= stat_card('Consultation value', money($summary['value'])) ?>
</div>

<?php card_open('', '', false); ?>
<?= filter_chip_html($filteredUser, 'calls.php') ?>
<form class="flex flex-wrap items-center gap-2 px-5 py-4 border-b border-slate-100">
    <?php if ($userFilter > 0): ?><input type="hidden" name="user" value="<?= $userFilter ?>"><?php endif; ?>
    <input name="q" value="<?= e($search) ?>" placeholder="Search by name or room" class="flex-1 min-w-[200px] px-3 py-2 rounded-lg border border-slate-200 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500">
    <select name="status" class="px-3 py-2 rounded-lg border border-slate-200 text-sm">
        <?php foreach (['all' => 'Any status', 'accepted' => 'In progress', 'ringing' => 'Ringing', 'ended' => 'Completed', 'missed' => 'Missed', 'rejected' => 'Declined'] as $k => $l): ?>
            <option value="<?= $k ?>" <?= $status === $k ? 'selected' : '' ?>><?= $l ?></option>
        <?php endforeach; ?>
    </select>
    <select name="type" class="px-3 py-2 rounded-lg border border-slate-200 text-sm">
        <option value="all">Video & voice</option>
        <option value="video" <?= $type === 'video' ? 'selected' : '' ?>>Video</option>
        <option value="audio" <?= $type === 'audio' ? 'selected' : '' ?>>Voice</option>
    </select>
    <button class="px-4 py-2 rounded-lg bg-brand-600 text-white text-sm font-medium hover:bg-brand-700">Filter</button>
    <?= xls_button() ?>
</form>

<?php if (!$calls): ?>
    <p class="px-5 py-10 text-center text-sm text-slate-500">No calls found.</p>
<?php else: ?>
<div class="overflow-x-auto">
<table class="w-full text-sm">
    <thead class="text-xs uppercase text-slate-500 bg-slate-50">
        <tr>
            <th class="text-left font-medium px-5 py-3">Caller → Receiver</th>
            <th class="text-left font-medium px-5 py-3">Type</th>
            <th class="text-left font-medium px-5 py-3">Status</th>
            <th class="text-left font-medium px-5 py-3">Duration</th>
            <th class="text-left font-medium px-5 py-3">Amount</th>
            <th class="text-left font-medium px-5 py-3">Started</th>
            <th class="px-5 py-3"></th>
        </tr>
    </thead>
    <tbody>
    <?php foreach ($calls as $c): ?>
        <tr class="table-row border-t border-slate-100">
            <td class="px-5 py-3">
                <div class="flex items-center gap-2">
                    <?= avatar_html($c['caller_name'], $c['caller_avatar'], 28) ?>
                    <a class="font-medium text-slate-900 hover:text-brand-700" href="user.php?id=<?= intval($c['caller_id']) ?>"><?= e($c['caller_name'] ?? 'Deleted user') ?></a>
                    <span class="text-slate-400">→</span>
                    <a class="font-medium text-slate-900 hover:text-brand-700" href="user.php?id=<?= intval($c['receiver_id']) ?>"><?= e($c['receiver_name'] ?? 'Deleted user') ?></a>
                </div>
            </td>
            <td class="px-5 py-3"><?= e($c['call_type'] === 'audio' ? 'Voice' : 'Video') ?></td>
            <td class="px-5 py-3"><?= call_status_badge($c['status']) ?></td>
            <td class="px-5 py-3"><?= e(duration($c['duration_seconds'])) ?></td>
            <td class="px-5 py-3"><?= (float)$c['total_cost'] > 0 ? money($c['total_cost']) : '—' ?></td>
            <td class="px-5 py-3 text-xs text-slate-500"><?= e(fmt_time($c['start_time'] ?: $c['created_at'])) ?></td>
            <td class="px-5 py-3 text-right whitespace-nowrap">
                <?php if ($c['note_count']): ?>
                    <a href="transcripts.php?room=<?= e(urlencode($c['room_id'])) ?>" class="text-brand-600 font-medium text-xs mr-2"><?= intval($c['note_count']) ?> messages</a>
                <?php endif; ?>
                <?php if (in_array($c['status'], ['ringing', 'accepted'], true)): ?>
                    <form method="post" class="inline" data-confirm="End this call for both people?">
                        <?= csrf_field() ?>
                        <input type="hidden" name="action" value="terminate">
                        <input type="hidden" name="room_id" value="<?= e($c['room_id']) ?>">
                        <input type="hidden" name="return_to" value="<?= e(current_page()) ?>">
                        <button class="px-2.5 py-1 rounded-lg border border-red-200 text-red-600 text-xs font-semibold hover:bg-red-50">Terminate</button>
                    </form>
                <?php endif; ?>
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
