<?php
/**
 * Admin: Razorpay orders (minute purchases) and wallet activity.
 */

require __DIR__ . '/_layout.php';
require_once __DIR__ . '/../helpers/wallet_helper.php';

$db = new Database();
try {
    WalletHelper::ensureSchema($conn, $db->getDriver());
} catch (Exception $e) {
    // tables exist
}

$status = $_GET['status'] ?? 'paid';
$search = trim($_GET['q'] ?? '');
[$limit, $offset, $page] = paginate(30);

$where = [];
$params = [];
if (in_array($status, ['paid', 'created', 'failed'], true)) {
    $where[] = "wo.status = :st";
    $params[':st'] = $status;
}
if ($search !== '') {
    $where[] = "(u.name LIKE :s1 OR wo.razorpay_order_id LIKE :s2 OR wo.razorpay_payment_id LIKE :s3)";
    foreach (['s1', 's2', 's3'] as $k) $params[":$k"] = "%$search%";
}
$userFilter = intval($_GET['user'] ?? 0);
if ($userFilter > 0) {
    $where[] = "wo.user_id = :u";
    $params[':u'] = $userFilter;
}
$filteredUser = $userFilter > 0 ? admin_user_name($conn, $userFilter) : null;
$whereSql = $where ? 'WHERE ' . implode(' AND ', $where) : '';
$from = "FROM wallet_orders wo LEFT JOIN users u ON u.id = wo.user_id";

$count = $conn->prepare("SELECT COUNT(*) $from $whereSql");
$count->execute($params);
$total = (int)$count->fetchColumn();

$stmt = $conn->prepare("SELECT wo.*, u.name, u.avatar $from $whereSql ORDER BY wo.id DESC LIMIT $limit OFFSET $offset");
$stmt->execute($params);
$orders = $stmt->fetchAll();

// ── XLS export ────────────────────────────────────────────────────────────
if (($_GET['export'] ?? '') === 'xls') {
    $all = $conn->prepare("SELECT wo.*, u.name $from $whereSql ORDER BY wo.id DESC");
    $all->execute($params);
    xls_export(
        'payments-' . date('Y-m-d') . '.xls',
        ['#', 'Client', 'Amount (₹)', 'Minutes', 'Status', 'Razorpay Order ID', 'Razorpay Payment ID', 'Date'],
        $all->fetchAll(),
        fn($r) => [
            $r['id'],
            $r['name'] ?? 'Deleted user',
            number_format((float)$r['amount_inr'], 2),
            intval($r['minutes']),
            $r['status'],
            $r['razorpay_order_id'] ?? '',
            $r['razorpay_payment_id'] ?? '',
            fmt_time($r['paid_at'] ?: $r['created_at']),
        ]
    );
}

$todayUtc = gmdate('Y-m-d H:i:s', strtotime('today'));
$monthUtc = gmdate('Y-m-d H:i:s', strtotime('first day of this month 00:00'));
$sum = function ($sql) use ($conn) { return (float)$conn->query($sql)->fetchColumn(); };
$kpi = [
    'all'    => $sum("SELECT COALESCE(SUM(amount_inr),0) FROM wallet_orders WHERE status = 'paid'"),
    'month'  => $sum("SELECT COALESCE(SUM(amount_inr),0) FROM wallet_orders WHERE status = 'paid' AND paid_at >= '$monthUtc'"),
    'today'  => $sum("SELECT COALESCE(SUM(amount_inr),0) FROM wallet_orders WHERE status = 'paid' AND paid_at >= '$todayUtc'"),
    'minutes'=> $sum("SELECT COALESCE(SUM(minutes),0) FROM wallet_orders WHERE status = 'paid'"),
];

$keyId = (string)AppSettings::get('razorpay_key_id', '');
$mode = strpos($keyId, 'rzp_live_') === 0 ? badge('Live mode', 'green') : badge('Test mode', 'amber');

admin_header('Payments', 'payments', 'Minute purchases through Razorpay', $mode);
?>

<div class="grid grid-cols-2 lg:grid-cols-4 gap-4 mb-6">
    <?= stat_card('Total collected', money($kpi['all'])) ?>
    <?= stat_card('This month', money($kpi['month'])) ?>
    <?= stat_card('Today', money($kpi['today'])) ?>
    <?= stat_card('Minutes sold', number_format($kpi['minutes'])) ?>
</div>

<?php card_open('', '', false); ?>
<?= filter_chip_html($filteredUser, 'payments.php') ?>
<form class="flex flex-wrap items-center gap-2 px-5 py-4 border-b border-slate-100">
    <?php if ($userFilter > 0): ?><input type="hidden" name="user" value="<?= $userFilter ?>"><?php endif; ?>
    <input name="q" value="<?= e($search) ?>" placeholder="Search name, order or payment ID" class="flex-1 min-w-[200px] px-3 py-2 rounded-lg border border-slate-200 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500">
    <select name="status" class="px-3 py-2 rounded-lg border border-slate-200 text-sm">
        <option value="paid" <?= $status === 'paid' ? 'selected' : '' ?>>Paid</option>
        <option value="created" <?= $status === 'created' ? 'selected' : '' ?>>Not completed</option>
        <option value="all" <?= $status === 'all' ? 'selected' : '' ?>>All</option>
    </select>
    <button class="px-4 py-2 rounded-lg bg-brand-600 text-white text-sm font-medium hover:bg-brand-700">Filter</button>
    <?= xls_button() ?>
</form>
<?php if (!$orders): ?>
    <p class="px-5 py-10 text-center text-sm text-slate-500">No payments found.</p>
<?php else: ?>
<div class="overflow-x-auto">
<table class="w-full text-sm">
    <thead class="text-xs uppercase text-slate-500 bg-slate-50">
        <tr>
            <th class="text-left font-medium px-5 py-3">Client</th>
            <th class="text-left font-medium px-5 py-3">Amount</th>
            <th class="text-left font-medium px-5 py-3">Minutes</th>
            <th class="text-left font-medium px-5 py-3">Status</th>
            <th class="text-left font-medium px-5 py-3">Razorpay IDs</th>
            <th class="text-left font-medium px-5 py-3">Date</th>
        </tr>
    </thead>
    <tbody>
    <?php foreach ($orders as $o): ?>
        <tr class="table-row border-t border-slate-100">
            <td class="px-5 py-3">
                <a href="user.php?id=<?= intval($o['user_id']) ?>" class="flex items-center gap-2">
                    <?= avatar_html($o['name'] ?? '?', $o['avatar'] ?? null, 28) ?>
                    <span class="font-medium text-slate-900"><?= e($o['name'] ?? 'Deleted user') ?></span>
                </a>
            </td>
            <td class="px-5 py-3 font-medium"><?= money($o['amount_inr']) ?></td>
            <td class="px-5 py-3"><?= intval($o['minutes']) ?></td>
            <td class="px-5 py-3"><?= $o['status'] === 'paid' ? badge('Paid', 'green') : ($o['status'] === 'failed' ? badge('Failed', 'red') : badge('Not completed', 'slate')) ?></td>
            <td class="px-5 py-3 font-mono text-xs text-slate-500">
                <?= e($o['razorpay_order_id']) ?><?php if ($o['razorpay_payment_id']): ?><br><?= e($o['razorpay_payment_id']) ?><?php endif; ?>
            </td>
            <td class="px-5 py-3 text-xs text-slate-500"><?= e(fmt_time($o['paid_at'] ?: $o['created_at'])) ?></td>
        </tr>
    <?php endforeach; ?>
    </tbody>
</table>
</div>
<?php endif; ?>
<?= pager_html($page, $limit, $total, true) ?>
<?php card_close(); ?>
<p class="mt-4 text-xs text-slate-500">"Not completed" means checkout was opened but the payment wasn't finished or verified, so no minutes were added.</p>

<?php admin_footer();
