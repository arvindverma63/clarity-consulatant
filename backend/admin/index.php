<?php
/**
 * Admin dashboard: platform KPIs and live activity.
 */

require __DIR__ . '/_layout.php';

/** Runs a query and returns its first column/row, or a default if the table doesn't exist yet. */
function q_val($conn, $sql, $default = 0) {
    try {
        $v = $conn->query($sql)->fetchColumn();
        return $v === false || $v === null ? $default : $v;
    } catch (PDOException $e) {
        return $default;
    }
}
function q_all($conn, $sql) {
    try {
        return $conn->query($sql)->fetchAll();
    } catch (PDOException $e) {
        return [];
    }
}

$todayUtc = gmdate('Y-m-d H:i:s', strtotime('today', time())); // midnight IST, in UTC

$stats = [
    'users'        => (int)q_val($conn, "SELECT COUNT(*) FROM users WHERE role IN ('client','consultant')"),
    'clients'      => (int)q_val($conn, "SELECT COUNT(*) FROM users WHERE role = 'client'"),
    'consultants'  => (int)q_val($conn, "SELECT COUNT(*) FROM users WHERE role = 'consultant'"),
    'online'       => (int)q_val($conn, "SELECT COUNT(*) FROM users WHERE role = 'consultant' AND is_online = 1"),
    'new_today'    => (int)q_val($conn, "SELECT COUNT(*) FROM users WHERE created_at >= '$todayUtc'"),
    'calls'        => (int)q_val($conn, "SELECT COUNT(*) FROM call_sessions WHERE status = 'ended' AND duration_seconds > 0"),
    'call_minutes' => (int)round(q_val($conn, "SELECT COALESCE(SUM(duration_seconds),0) FROM call_sessions WHERE status = 'ended'") / 60),
    'call_value'   => (float)q_val($conn, "SELECT COALESCE(SUM(total_cost),0) FROM call_sessions WHERE status = 'ended'"),
    'revenue'      => (float)q_val($conn, "SELECT COALESCE(SUM(amount_inr),0) FROM wallet_orders WHERE status = 'paid'"),
    'revenue_today'=> (float)q_val($conn, "SELECT COALESCE(SUM(amount_inr),0) FROM wallet_orders WHERE status = 'paid' AND paid_at >= '$todayUtc'"),
    'orders_paid'  => (int)q_val($conn, "SELECT COUNT(*) FROM wallet_orders WHERE status = 'paid'"),
    'chats'        => (int)q_val($conn, "SELECT COUNT(*) FROM chat_conversations"),
    'msgs_today'   => (int)q_val($conn, "SELECT COUNT(*) FROM chat_messages WHERE created_at >= '$todayUtc'"),
    'payout_count' => (int)q_val($conn, "SELECT COUNT(*) FROM payout_requests WHERE status = 'pending'"),
    'payout_sum'   => (float)q_val($conn, "SELECT COALESCE(SUM(amount_inr),0) FROM payout_requests WHERE status = 'pending'"),
];

$liveCalls = q_all($conn, "
    SELECT cs.room_id, cs.call_type, cs.status, cs.start_time, cs.created_at,
           c.name AS caller_name, c.avatar AS caller_avatar, r.name AS receiver_name, r.avatar AS receiver_avatar
    FROM call_sessions cs
    LEFT JOIN users c ON c.id = cs.caller_id LEFT JOIN users r ON r.id = cs.receiver_id
    WHERE cs.status IN ('ringing','accepted') ORDER BY cs.id DESC LIMIT 20");

$recentChats = q_all($conn, "
    SELECT cc.id, cc.last_message, cc.last_message_at, cc.client_blocked, cc.consultant_blocked,
           cl.name AS client_name, cl.avatar AS client_avatar, co.name AS consultant_name
    FROM chat_conversations cc
    JOIN users cl ON cl.id = cc.client_id JOIN users co ON co.id = cc.consultant_id
    ORDER BY cc.last_message_at IS NULL, cc.last_message_at DESC LIMIT 6");

$recentPayments = q_all($conn, "
    SELECT wo.amount_inr, wo.minutes, wo.status, wo.created_at, wo.paid_at, u.id AS user_id, u.name
    FROM wallet_orders wo JOIN users u ON u.id = wo.user_id ORDER BY wo.id DESC LIMIT 6");

$newUsers = q_all($conn, "SELECT id, name, email, phone, role, avatar, created_at FROM users
    WHERE role IN ('client','consultant') ORDER BY id DESC LIMIT 6");

$refresh = '<a href="index.php" class="px-3 py-2 rounded-lg border border-slate-200 text-sm text-slate-600 hover:bg-slate-50">Refresh</a>';
admin_header('Dashboard', 'dashboard', 'Updated ' . date('d M Y, h:i A') . ' IST', $refresh);
?>

<div class="grid grid-cols-2 lg:grid-cols-4 gap-4">
    <?= stat_card('Users', number_format($stats['users']), $stats['clients'] . ' clients · ' . $stats['consultants'] . ' consultants', 'users.php') ?>
    <?= stat_card('Consultants online', $stats['online'] . ' / ' . $stats['consultants'], 'Available for calls now', 'consultants.php') ?>
    <?= stat_card('Revenue (Razorpay)', money($stats['revenue']), money($stats['revenue_today']) . ' today · ' . $stats['orders_paid'] . ' orders', 'payments.php') ?>
    <?= stat_card('Pending payouts', money($stats['payout_sum']), $stats['payout_count'] . ' request' . ($stats['payout_count'] === 1 ? '' : 's') . ' to review', 'payouts.php') ?>
    <?= stat_card('Completed calls', number_format($stats['calls']), number_format($stats['call_minutes']) . ($stats['call_minutes'] === 1 ? ' minute' : ' minutes'), 'calls.php') ?>
    <?= stat_card('Consultation value', money($stats['call_value']), 'Billed to clients by the minute', 'calls.php') ?>
    <?= stat_card('Chats', number_format($stats['chats']), $stats['msgs_today'] . ' messages today', 'chats.php') ?>
    <?= stat_card('New sign-ups today', number_format($stats['new_today']), 'Clients and consultants', 'users.php') ?>
</div>

<div class="mt-6">
    <?php card_open('Live calls', badge(count($liveCalls) . ' active', count($liveCalls) ? 'green' : 'slate'), false); ?>
    <?php if (!$liveCalls): ?>
        <p class="px-5 py-8 text-center text-sm text-slate-500">No calls are ringing or in progress.</p>
    <?php else: ?>
        <div class="overflow-x-auto">
        <table class="w-full text-sm">
            <tbody>
            <?php foreach ($liveCalls as $c): ?>
                <tr class="border-t border-slate-100 first:border-t-0">
                    <td class="px-5 py-3">
                        <div class="flex items-center gap-3">
                            <?= avatar_html($c['caller_name'], $c['caller_avatar'], 32) ?>
                            <div><span class="font-medium text-slate-900"><?= e($c['caller_name'] ?? 'Unknown') ?></span>
                                <span class="text-slate-400 mx-1">→</span>
                                <span class="font-medium text-slate-900"><?= e($c['receiver_name'] ?? 'Unknown') ?></span>
                                <div class="text-xs text-slate-500"><?= e(ucfirst($c['call_type'])) ?> · started <?= e(time_ago($c['start_time'] ?: $c['created_at'])) ?></div>
                            </div>
                        </div>
                    </td>
                    <td class="px-5 py-3"><?= $c['status'] === 'accepted' ? badge('In progress', 'green') : badge('Ringing', 'amber') ?></td>
                    <td class="px-5 py-3 text-right">
                        <form method="post" action="calls.php" data-confirm="End this call for both people?">
                            <?= csrf_field() ?>
                            <input type="hidden" name="action" value="terminate">
                            <input type="hidden" name="room_id" value="<?= e($c['room_id']) ?>">
                            <input type="hidden" name="return_to" value="index.php">
                            <button class="px-3 py-1.5 rounded-lg border border-red-200 text-red-600 text-xs font-semibold hover:bg-red-50">Terminate</button>
                        </form>
                    </td>
                </tr>
            <?php endforeach; ?>
            </tbody>
        </table>
        </div>
    <?php endif; ?>
    <?php card_close(); ?>
</div>

<div class="mt-6 grid grid-cols-1 xl:grid-cols-3 gap-6">
    <div>
        <?php card_open('Recent chats', '<a href="chats.php" class="text-sm text-brand-600 font-medium">View all</a>', false); ?>
        <?php if (!$recentChats): ?>
            <p class="px-5 py-8 text-center text-sm text-slate-500">No chats yet.</p>
        <?php else: foreach ($recentChats as $ch): ?>
            <a href="chat.php?id=<?= intval($ch['id']) ?>" class="flex items-center gap-3 px-5 py-3 border-t border-slate-100 first:border-t-0 hover:bg-slate-50">
                <?= avatar_html($ch['client_name'], $ch['client_avatar'], 36) ?>
                <div class="min-w-0 flex-1">
                    <div class="text-sm font-medium text-slate-900 truncate"><?= e($ch['client_name']) ?> <span class="text-slate-400">↔</span> <?= e($ch['consultant_name']) ?></div>
                    <div class="text-xs text-slate-500 truncate"><?= e($ch['last_message'] ?: 'No messages yet') ?></div>
                </div>
                <div class="text-xs text-slate-400 shrink-0"><?= e(time_ago($ch['last_message_at'])) ?></div>
            </a>
        <?php endforeach; endif; ?>
        <?php card_close(); ?>
    </div>

    <div>
        <?php card_open('Recent payments', '<a href="payments.php" class="text-sm text-brand-600 font-medium">View all</a>', false); ?>
        <?php if (!$recentPayments): ?>
            <p class="px-5 py-8 text-center text-sm text-slate-500">No payments yet.</p>
        <?php else: foreach ($recentPayments as $p): ?>
            <a href="user.php?id=<?= intval($p['user_id']) ?>" class="flex items-center justify-between gap-3 px-5 py-3 border-t border-slate-100 first:border-t-0 hover:bg-slate-50">
                <div class="min-w-0">
                    <div class="text-sm font-medium text-slate-900 truncate"><?= e($p['name']) ?></div>
                    <div class="text-xs text-slate-500"><?= intval($p['minutes']) ?> min · <?= e(time_ago($p['paid_at'] ?: $p['created_at'])) ?></div>
                </div>
                <div class="text-right shrink-0">
                    <div class="text-sm font-semibold text-slate-900"><?= money($p['amount_inr']) ?></div>
                    <?= $p['status'] === 'paid' ? badge('Paid', 'green') : ($p['status'] === 'failed' ? badge('Failed', 'red') : badge('Not completed', 'slate')) ?>
                </div>
            </a>
        <?php endforeach; endif; ?>
        <?php card_close(); ?>
    </div>

    <div>
        <?php card_open('New users', '<a href="users.php" class="text-sm text-brand-600 font-medium">View all</a>', false); ?>
        <?php foreach ($newUsers as $u): ?>
            <a href="user.php?id=<?= intval($u['id']) ?>" class="flex items-center gap-3 px-5 py-3 border-t border-slate-100 first:border-t-0 hover:bg-slate-50">
                <?= avatar_html($u['name'], $u['avatar'], 36) ?>
                <div class="min-w-0 flex-1">
                    <div class="text-sm font-medium text-slate-900 truncate"><?= e($u['name']) ?></div>
                    <div class="text-xs text-slate-500 truncate"><?= e(contact_label($u)) ?></div>
                </div>
                <div class="text-right shrink-0"><?= role_badge($u['role']) ?><div class="text-xs text-slate-400 mt-1"><?= e(time_ago($u['created_at'])) ?></div></div>
            </a>
        <?php endforeach; ?>
        <?php card_close(); ?>
    </div>
</div>

<?php admin_footer();
