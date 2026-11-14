<?php
/**
 * Admin: one user's profile and activity (wallet, calls, chats, payments, payouts).
 */

require __DIR__ . '/_layout.php';
require_once __DIR__ . '/../helpers/phone_auth_helper.php';
PhoneAuthHelper::ensurePhoneColumn($conn);

function rows($conn, $sql, $params) {
    try {
        $s = $conn->prepare($sql);
        $s->execute($params);
        return $s->fetchAll();
    } catch (PDOException $e) {
        return [];
    }
}

$id = intval($_GET['id'] ?? 0);
$stmt = $conn->prepare("SELECT * FROM users WHERE id = :id");
$stmt->execute([':id' => $id]);
$u = $stmt->fetch();
if (!$u) {
    flash('User not found.', 'error');
    header('Location: users.php');
    exit;
}
$isConsultant = $u['role'] === 'consultant';

$calls = rows($conn, "
    SELECT cs.*, c.name AS caller_name, r.name AS receiver_name
    FROM call_sessions cs LEFT JOIN users c ON c.id = cs.caller_id LEFT JOIN users r ON r.id = cs.receiver_id
    WHERE cs.caller_id = :a OR cs.receiver_id = :b ORDER BY cs.id DESC LIMIT 20", [':a' => $id, ':b' => $id]);

$chats = rows($conn, "
    SELECT cc.id, cc.last_message, cc.last_message_at, p.name AS peer_name, p.avatar AS peer_avatar,
           (SELECT COUNT(*) FROM chat_messages m WHERE m.conversation_id = cc.id) AS message_count
    FROM chat_conversations cc
    JOIN users p ON p.id = CASE WHEN cc.client_id = :a THEN cc.consultant_id ELSE cc.client_id END
    WHERE cc.client_id = :b OR cc.consultant_id = :c
    ORDER BY cc.last_message_at IS NULL, cc.last_message_at DESC LIMIT 20", [':a' => $id, ':b' => $id, ':c' => $id]);

/** Card header link to the full, filtered list for this user. */
$viewAll = function ($href) {
    return '<a href="' . e($href) . '" class="text-sm text-brand-600 font-medium hover:underline">View all</a>';
};

$orders = rows($conn, "SELECT * FROM wallet_orders WHERE user_id = :u ORDER BY id DESC LIMIT 20", [':u' => $id]);
$txns = rows($conn, "SELECT * FROM wallet_transactions WHERE user_id = :u ORDER BY id DESC LIMIT 20", [':u' => $id]);
$payouts = $isConsultant ? rows($conn, "SELECT * FROM payout_requests WHERE consultant_id = :u ORDER BY id DESC LIMIT 20", [':u' => $id]) : [];

$earnedStmt = $conn->prepare("SELECT COALESCE(SUM(total_cost), 0) FROM call_sessions WHERE receiver_id = :u AND status = 'ended'");
$earnedStmt->execute([':u' => $id]);
$earned = (float)$earnedStmt->fetchColumn();

admin_header($u['name'], 'users', ucfirst($u['role']) . ' · joined ' . fmt_time($u['created_at'], 'd M Y'),
    '<a href="users.php" class="px-3 py-2 rounded-lg border border-slate-200 text-sm text-slate-600 hover:bg-slate-50">All users</a>');
?>

<div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
    <div class="space-y-6">
        <?php card_open(); ?>
            <div class="flex flex-col items-center text-center">
                <?= avatar_html($u['name'], $u['avatar'], 80) ?>
                <div class="mt-3 text-lg font-semibold text-slate-900"><?= e($u['name']) ?></div>
                <?php if ($u['title']): ?><div class="text-sm text-slate-500"><?= e($u['title']) ?></div><?php endif; ?>
                <div class="mt-2 flex gap-2"><?= role_badge($u['role']) ?><?= $u['is_online'] ? badge('Online', 'green') : badge('Offline', 'slate') ?></div>
            </div>
            <dl class="mt-6 text-sm space-y-3">
                <div class="flex justify-between gap-4"><dt class="text-slate-500">Contact</dt><dd class="font-medium text-right break-all"><?= e(contact_label($u)) ?></dd></div>
                <div class="flex justify-between gap-4"><dt class="text-slate-500">User ID</dt><dd class="font-medium">#<?= intval($u['id']) ?></dd></div>
                <?php if ($isConsultant): ?>
                    <div class="flex justify-between gap-4"><dt class="text-slate-500">Category</dt><dd class="font-medium"><?= e($u['category'] ?: '—') ?></dd></div>
                    <div class="flex justify-between gap-4"><dt class="text-slate-500">Rate</dt><dd class="font-medium">₹<?= number_format((float)$u['hourly_rate'], 0) ?>/hr</dd></div>
                    <div class="flex justify-between gap-4"><dt class="text-slate-500">Rating</dt><dd class="font-medium"><?= intval($u['reviews_count']) ? number_format((float)$u['rating'], 1) . ' (' . intval($u['reviews_count']) . ')' : '—' ?></dd></div>
                    <div class="flex justify-between gap-4"><dt class="text-slate-500">Earned from calls</dt><dd class="font-medium"><?= money($earned) ?></dd></div>
                <?php else: ?>
                    <div class="flex justify-between gap-4"><dt class="text-slate-500">Minutes left</dt><dd class="font-medium"><?= intval($u['available_minutes'] ?? 0) ?></dd></div>
                    <div class="flex justify-between gap-4"><dt class="text-slate-500">Wallet balance</dt><dd class="font-medium"><?= money($u['wallet_balance'] ?? 0) ?></dd></div>
                <?php endif; ?>
                <div class="flex justify-between gap-4"><dt class="text-slate-500">Push notifications</dt><dd class="font-medium"><?= $u['device_token'] ? 'Registered' : 'No device' ?></dd></div>
            </dl>
            <?php if ($isConsultant && $u['bio']): ?>
                <p class="mt-5 text-sm text-slate-600 leading-relaxed"><?= nl2br(e($u['bio'])) ?></p>
            <?php endif; ?>
        <?php card_close(); ?>

        <?php if ($u['role'] !== 'admin'): ?>
        <?php card_open('Actions'); ?>
            <div class="space-y-2">
                <?php if ($isConsultant): ?>
                    <form method="post" action="users.php">
                        <?= csrf_field() ?>
                        <input type="hidden" name="action" value="set_online">
                        <input type="hidden" name="user_id" value="<?= intval($u['id']) ?>">
                        <input type="hidden" name="online" value="<?= $u['is_online'] ? 0 : 1 ?>">
                        <input type="hidden" name="return_to" value="user.php?id=<?= intval($u['id']) ?>">
                        <button class="w-full px-3 py-2 rounded-lg border border-slate-200 text-sm text-slate-700 hover:bg-slate-50"><?= $u['is_online'] ? 'Set as away' : 'Set as online' ?></button>
                    </form>
                    <a href="consultants.php?q=<?= e(urlencode($u['name'])) ?>" class="block w-full text-center px-3 py-2 rounded-lg border border-slate-200 text-sm text-slate-700 hover:bg-slate-50">Manage sign-in (Gmail or number)</a>
                <?php endif; ?>
                <form method="post" action="users.php" data-confirm="Delete <?= e($u['name']) ?>? Their account and chats will be removed permanently. Payment records are kept.">
                    <?= csrf_field() ?>
                    <input type="hidden" name="action" value="delete">
                    <input type="hidden" name="user_id" value="<?= intval($u['id']) ?>">
                    <input type="hidden" name="return_to" value="users.php">
                    <button class="w-full px-3 py-2 rounded-lg border border-red-200 text-sm text-red-600 hover:bg-red-50">Delete user</button>
                </form>
            </div>
        <?php card_close(); ?>
        <?php endif; ?>
    </div>

    <div class="lg:col-span-2 space-y-6">
        <?php card_open('Chats', $viewAll('chats.php?user=' . $id), false); ?>
        <?php if (!$chats): ?><p class="px-5 py-6 text-sm text-slate-500">No chats.</p><?php endif; ?>
        <?php foreach ($chats as $ch): ?>
            <a href="chat.php?id=<?= intval($ch['id']) ?>" class="flex items-center gap-3 px-5 py-3 border-t border-slate-100 first:border-t-0 hover:bg-slate-50">
                <?= avatar_html($ch['peer_name'], $ch['peer_avatar'], 32) ?>
                <div class="min-w-0 flex-1"><div class="text-sm font-medium text-slate-900"><?= e($ch['peer_name']) ?></div>
                    <div class="text-xs text-slate-500 truncate"><?= e($ch['last_message'] ?: 'No messages') ?></div></div>
                <div class="text-right text-xs text-slate-400 shrink-0"><?= intval($ch['message_count']) ?> msgs<br><?= e(time_ago($ch['last_message_at'])) ?></div>
            </a>
        <?php endforeach; ?>
        <?php card_close(); ?>

        <?php card_open('Calls', $viewAll('calls.php?user=' . $id), false); ?>
        <?php if (!$calls): ?><p class="px-5 py-6 text-sm text-slate-500">No calls.</p><?php else: ?>
        <div class="overflow-x-auto"><table class="w-full text-sm">
            <thead class="text-xs uppercase text-slate-500 bg-slate-50"><tr>
                <th class="text-left font-medium px-5 py-2">With</th><th class="text-left font-medium px-5 py-2">Type</th>
                <th class="text-left font-medium px-5 py-2">Status</th><th class="text-left font-medium px-5 py-2">Duration</th>
                <th class="text-left font-medium px-5 py-2">Amount</th><th class="text-left font-medium px-5 py-2">When</th></tr></thead>
            <tbody>
            <?php foreach ($calls as $c): $outgoing = intval($c['caller_id']) === $id; ?>
                <tr class="border-t border-slate-100">
                    <td class="px-5 py-2.5"><?= $outgoing ? '→ ' : '← ' ?><?= e($outgoing ? $c['receiver_name'] : $c['caller_name']) ?></td>
                    <td class="px-5 py-2.5"><?= e(ucfirst($c['call_type'])) ?></td>
                    <td class="px-5 py-2.5"><?= call_status_badge($c['status']) ?></td>
                    <td class="px-5 py-2.5"><?= e(duration($c['duration_seconds'])) ?></td>
                    <td class="px-5 py-2.5"><?= (float)$c['total_cost'] > 0 ? money($c['total_cost']) : '—' ?></td>
                    <td class="px-5 py-2.5 text-xs text-slate-500"><?= e(fmt_time($c['created_at'])) ?></td>
                </tr>
            <?php endforeach; ?>
            </tbody></table></div>
        <?php endif; ?>
        <?php card_close(); ?>

        <?php if (!$isConsultant): ?>
        <?php card_open('Payments', $viewAll('payments.php?status=all&user=' . $id), false); ?>
        <?php if (!$orders): ?><p class="px-5 py-6 text-sm text-slate-500">No payments.</p><?php else: ?>
        <div class="overflow-x-auto"><table class="w-full text-sm">
            <thead class="text-xs uppercase text-slate-500 bg-slate-50"><tr>
                <th class="text-left font-medium px-5 py-2">Amount</th><th class="text-left font-medium px-5 py-2">Minutes</th>
                <th class="text-left font-medium px-5 py-2">Status</th><th class="text-left font-medium px-5 py-2">Razorpay</th>
                <th class="text-left font-medium px-5 py-2">When</th></tr></thead>
            <tbody>
            <?php foreach ($orders as $o): ?>
                <tr class="border-t border-slate-100">
                    <td class="px-5 py-2.5 font-medium"><?= money($o['amount_inr']) ?></td>
                    <td class="px-5 py-2.5"><?= intval($o['minutes']) ?></td>
                    <td class="px-5 py-2.5"><?= $o['status'] === 'paid' ? badge('Paid', 'green') : ($o['status'] === 'failed' ? badge('Failed', 'red') : badge('Not completed', 'slate')) ?></td>
                    <td class="px-5 py-2.5 font-mono text-xs text-slate-500"><?= e($o['razorpay_payment_id'] ?: $o['razorpay_order_id']) ?></td>
                    <td class="px-5 py-2.5 text-xs text-slate-500"><?= e(fmt_time($o['paid_at'] ?: $o['created_at'])) ?></td>
                </tr>
            <?php endforeach; ?>
            </tbody></table></div>
        <?php endif; ?>
        <?php card_close(); ?>
        <?php endif; ?>

        <?php if ($isConsultant): ?>
        <?php card_open('Payout requests', $viewAll('payouts.php?status=all&user=' . $id), false); ?>
        <?php if (!$payouts): ?><p class="px-5 py-6 text-sm text-slate-500">No payout requests.</p><?php endif; ?>
        <?php foreach ($payouts as $p): ?>
            <div class="flex items-center justify-between px-5 py-3 border-t border-slate-100 first:border-t-0 text-sm">
                <div><div class="font-medium"><?= money($p['amount_inr']) ?></div><div class="text-xs text-slate-500"><?= e(strtoupper($p['method'])) ?> · <?= e($p['account_details']) ?></div></div>
                <div class="text-right"><?= $p['status'] === 'paid' ? badge('Paid', 'green') : ($p['status'] === 'rejected' ? badge('Rejected', 'red') : badge('Pending', 'amber')) ?>
                    <div class="text-xs text-slate-400 mt-1"><?= e(fmt_time($p['created_at'], 'd M Y')) ?></div></div>
            </div>
        <?php endforeach; ?>
        <?php card_close(); ?>
        <?php endif; ?>

        <?php card_open('Wallet activity', '<span class="text-xs text-slate-400">Latest 20</span>', false); ?>
        <?php if (!$txns): ?><p class="px-5 py-6 text-sm text-slate-500">No wallet activity.</p><?php endif; ?>
        <?php foreach ($txns as $t): ?>
            <div class="flex items-center justify-between px-5 py-3 border-t border-slate-100 first:border-t-0 text-sm">
                <div class="min-w-0"><div class="truncate"><?= e($t['description']) ?></div><div class="text-xs text-slate-400"><?= e(fmt_time($t['created_at'])) ?></div></div>
                <div class="font-medium shrink-0 <?= $t['type'] === 'credit' ? 'text-emerald-700' : 'text-red-600' ?>"><?= $t['type'] === 'credit' ? '+' : '−' ?><?= intval($t['minutes_added']) ?> min</div>
            </div>
        <?php endforeach; ?>
        <?php card_close(); ?>
    </div>
</div>

<?php admin_footer();
