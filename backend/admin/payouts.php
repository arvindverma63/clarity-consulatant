<?php
/**
 * Admin: consultant payout requests. Pay the consultant outside the app (UPI/bank),
 * then mark the request Paid, or Reject it (the amount returns to their available balance).
 */

require __DIR__ . '/_layout.php';
require_once __DIR__ . '/../helpers/payout_helper.php';

$db = new Database();
PayoutHelper::ensureSchema($conn, $db->getDriver());

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    require_post_csrf();
    $id = intval($_POST['id'] ?? 0);
    $status = $_POST['status'] ?? '';
    $note = trim($_POST['note'] ?? '');
    if (in_array($status, ['paid', 'rejected'], true)) {
        $stmt = $conn->prepare("UPDATE payout_requests SET status = :s, admin_note = :n, updated_at = :t WHERE id = :id AND status = 'pending'");
        $stmt->execute([':s' => $status, ':n' => $note ?: null, ':t' => gmdate('Y-m-d H:i:s'), ':id' => $id]);
        flash($stmt->rowCount() ? "Request #$id marked $status." : "Request #$id was already processed.", $stmt->rowCount() ? 'success' : 'error');
    }
    redirect_back('payouts.php');
}

$filter = $_GET['status'] ?? 'pending';
if (!in_array($filter, ['pending', 'paid', 'rejected', 'all'], true)) $filter = 'pending';
$userFilter = intval($_GET['user'] ?? 0);
[$limit, $offset, $page] = paginate(25);

$where = [];
$params = [];
if ($filter !== 'all') {
    $where[] = "p.status = :s";
    $params[':s'] = $filter;
}
if ($userFilter > 0) {
    $where[] = "p.consultant_id = :u";
    $params[':u'] = $userFilter;
}
$whereSql = $where ? 'WHERE ' . implode(' AND ', $where) : '';
$count = $conn->prepare("SELECT COUNT(*) FROM payout_requests p $whereSql");
$count->execute($params);
$total = (int)$count->fetchColumn();

$q = $conn->prepare("SELECT p.*, u.name, u.phone, u.avatar FROM payout_requests p LEFT JOIN users u ON u.id = p.consultant_id
    $whereSql ORDER BY p.id DESC LIMIT $limit OFFSET $offset");
$q->execute($params);
$rows = $q->fetchAll();

// ── XLS export ────────────────────────────────────────────────────────────
if (($_GET['export'] ?? '') === 'xls') {
    $all = $conn->prepare("SELECT p.*, u.name, u.phone FROM payout_requests p LEFT JOIN users u ON u.id = p.consultant_id $whereSql ORDER BY p.id DESC");
    $all->execute($params);
    xls_export(
        'payouts-' . date('Y-m-d') . '.xls',
        ['#', 'Consultant', 'Phone', 'Amount (₹)', 'Method', 'Account / UPI', 'Status', 'Admin note', 'Requested at', 'Updated at'],
        $all->fetchAll(),
        fn($r) => [
            $r['id'],
            $r['name'] ?? 'Deleted user',
            $r['phone'] ?? '',
            number_format((float)$r['amount_inr'], 2),
            strtoupper($r['method'] ?? ''),
            $r['account_details'] ?? '',
            $r['status'],
            $r['admin_note'] ?? '',
            fmt_time($r['created_at']),
            fmt_time($r['updated_at']),
        ]
    );
}
$filteredUser = $userFilter > 0 ? admin_user_name($conn, $userFilter) : null;

$sums = [];
foreach ($conn->query("SELECT status, COUNT(*) AS n, COALESCE(SUM(amount_inr),0) AS total FROM payout_requests GROUP BY status")->fetchAll() as $r) {
    $sums[$r['status']] = $r;
}

admin_header('Payouts', 'payouts', 'Consultant withdrawal requests');
?>

<div class="grid grid-cols-1 sm:grid-cols-3 gap-4 mb-6">
    <?= stat_card('Pending', money($sums['pending']['total'] ?? 0), intval($sums['pending']['n'] ?? 0) . ' requests', '?status=pending') ?>
    <?= stat_card('Paid out', money($sums['paid']['total'] ?? 0), intval($sums['paid']['n'] ?? 0) . ' requests', '?status=paid') ?>
    <?= stat_card('Rejected', money($sums['rejected']['total'] ?? 0), intval($sums['rejected']['n'] ?? 0) . ' requests', '?status=rejected') ?>
</div>

<?php
$tabs = '';
foreach (['pending' => 'Pending', 'paid' => 'Paid', 'rejected' => 'Rejected', 'all' => 'All'] as $k => $label) {
    $href = '?' . e(http_build_query(array_filter(['status' => $k, 'user' => $userFilter ?: null])));
    $tabs .= '<a href="' . $href . '" class="px-3 py-1.5 rounded-lg text-sm ' . ($filter === $k ? 'bg-brand-600 text-white font-medium' : 'text-slate-600 hover:bg-slate-100') . '">' . $label . '</a>';
}
card_open('Requests', $tabs . xls_button(), false);
?>
<?= filter_chip_html($filteredUser, 'payouts.php?status=' . $filter) ?>
<?php if (!$rows): ?>
    <p class="px-5 py-10 text-center text-sm text-slate-500">No <?= $filter === 'all' ? '' : e($filter) ?> requests.</p>
<?php else: ?>
<div class="overflow-x-auto">
<table class="w-full text-sm">
    <thead class="text-xs uppercase text-slate-500 bg-slate-50">
        <tr>
            <th class="text-left font-medium px-5 py-3">Consultant</th>
            <th class="text-left font-medium px-5 py-3">Amount</th>
            <th class="text-left font-medium px-5 py-3">Pay to</th>
            <th class="text-left font-medium px-5 py-3">Requested</th>
            <th class="text-left font-medium px-5 py-3">Status</th>
        </tr>
    </thead>
    <tbody>
    <?php foreach ($rows as $r): ?>
        <tr class="border-t border-slate-100 align-top">
            <td class="px-5 py-3">
                <a href="user.php?id=<?= intval($r['consultant_id']) ?>" class="flex items-center gap-3">
                    <?= avatar_html($r['name'] ?? '?', $r['avatar'] ?? null, 32) ?>
                    <div><div class="font-medium text-slate-900"><?= e($r['name'] ?? 'Deleted user') ?></div><div class="text-xs text-slate-500">#<?= intval($r['id']) ?> · <?= e($r['phone'] ?? '') ?></div></div>
                </a>
            </td>
            <td class="px-5 py-3 font-semibold text-slate-900"><?= money($r['amount_inr']) ?></td>
            <td class="px-5 py-3">
                <div class="text-xs uppercase text-slate-500"><?= e($r['method'] === 'upi' ? 'UPI' : 'Bank transfer') ?></div>
                <div class="font-mono text-xs text-slate-800 break-all max-w-xs"><?= e($r['account_details']) ?></div>
            </td>
            <td class="px-5 py-3 text-xs text-slate-500"><?= e(fmt_time($r['created_at'])) ?></td>
            <td class="px-5 py-3">
                <?= $r['status'] === 'paid' ? badge('Paid', 'green') : ($r['status'] === 'rejected' ? badge('Rejected', 'red') : badge('Pending', 'amber')) ?>
                <?php if ($r['admin_note']): ?><div class="text-xs text-slate-500 mt-1"><?= e($r['admin_note']) ?></div><?php endif; ?>
                <?php if ($r['status'] === 'pending'): ?>
                    <form method="post" class="mt-2 flex flex-col gap-1.5 max-w-[220px]">
                        <?= csrf_field() ?>
                        <input type="hidden" name="id" value="<?= intval($r['id']) ?>">
                        <input type="hidden" name="return_to" value="<?= e(current_page()) ?>">
                        <input name="note" placeholder="UTR / note (optional)" class="px-2 py-1.5 rounded-lg border border-slate-200 text-xs">
                        <div class="flex gap-1.5">
                            <button name="status" value="paid" class="flex-1 px-2 py-1.5 rounded-lg bg-emerald-600 text-white text-xs font-semibold hover:bg-emerald-700">Mark paid</button>
                            <button name="status" value="rejected" class="flex-1 px-2 py-1.5 rounded-lg border border-red-200 text-red-600 text-xs font-semibold hover:bg-red-50">Reject</button>
                        </div>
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
<p class="mt-4 text-xs text-slate-500">Send the money to the consultant's UPI ID or bank account first, then mark the request as paid. Rejected amounts go back to the consultant's available balance.</p>

<?php admin_footer();
