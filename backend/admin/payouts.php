<?php
/**
 * Admin: consultant payout requests. Pay the consultant outside the app (UPI/bank),
 * then mark the request Paid, or Reject it (the amount returns to their available balance).
 */

require_once __DIR__ . '/auth_check.php';
require_once __DIR__ . '/../helpers/payout_helper.php';
requireAdmin();

if (empty($_SESSION['csrf_token'])) {
    $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
}

$db = new Database();
$conn = getAdminDb();
$message = '';
$isError = false;

if ($conn) {
    PayoutHelper::ensureSchema($conn, $db->getDriver());
}

if ($_SERVER['REQUEST_METHOD'] === 'POST' && $conn) {
    if (!hash_equals($_SESSION['csrf_token'], $_POST['csrf_token'] ?? '')) {
        $message = 'Session expired. Reload the page and try again.';
        $isError = true;
    } else {
        $id = intval($_POST['id'] ?? 0);
        $status = $_POST['status'] ?? '';
        $note = trim($_POST['note'] ?? '');
        if (in_array($status, ['paid', 'rejected'], true)) {
            $stmt = $conn->prepare("UPDATE payout_requests SET status = :s, admin_note = :n, updated_at = :t WHERE id = :id AND status = 'pending'");
            $stmt->execute([':s' => $status, ':n' => $note ?: null, ':t' => gmdate('Y-m-d H:i:s'), ':id' => $id]);
            $message = $stmt->rowCount() ? "Request #$id marked $status." : "Request #$id was already processed.";
        }
    }
}

$filter = $_GET['status'] ?? 'pending';
if (!in_array($filter, ['pending', 'paid', 'rejected', 'all'], true)) $filter = 'pending';
$sql = "SELECT p.*, u.name, u.phone FROM payout_requests p JOIN users u ON u.id = p.consultant_id"
     . ($filter === 'all' ? '' : " WHERE p.status = :s") . " ORDER BY p.id DESC LIMIT 200";
$rows = [];
if ($conn) {
    $q = $conn->prepare($sql);
    $q->execute($filter === 'all' ? [] : [':s' => $filter]);
    $rows = $q->fetchAll();
}
$csrf = htmlspecialchars($_SESSION['csrf_token']);
$badge = ['pending' => 'bg-amber-100 text-amber-700', 'paid' => 'bg-emerald-100 text-emerald-700', 'rejected' => 'bg-red-100 text-red-700'];
?>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Clarity • Payouts</title>
    <script src="https://cdn.tailwindcss.com"></script>
</head>
<body class="bg-slate-50 min-h-screen">
<div class="max-w-5xl mx-auto px-4 py-10">
    <a href="index.php" class="text-xs font-bold text-indigo-600 hover:underline">&larr; Back to dashboard</a>
    <h1 class="mt-4 font-black text-slate-900 text-2xl">Payout requests</h1>
    <p class="text-sm text-slate-500 mt-1">Send the money to the consultant's UPI or bank account first, then mark the request as paid.</p>

    <div class="mt-5 flex gap-2 text-sm">
        <?php foreach (['pending' => 'Pending', 'paid' => 'Paid', 'rejected' => 'Rejected', 'all' => 'All'] as $k => $label): ?>
            <a href="?status=<?= $k ?>" class="px-3 py-1.5 rounded-lg font-semibold <?= $filter === $k ? 'bg-indigo-600 text-white' : 'bg-white border border-slate-200 text-slate-600' ?>"><?= $label ?></a>
        <?php endforeach; ?>
    </div>

    <?php if ($message): ?>
        <div class="mt-5 p-3 rounded-xl text-sm font-semibold <?= $isError ? 'bg-red-50 text-red-700 border border-red-200' : 'bg-emerald-50 text-emerald-700 border border-emerald-200' ?>">
            <?= htmlspecialchars($message) ?>
        </div>
    <?php endif; ?>

    <div class="mt-5 bg-white border border-slate-200 rounded-2xl overflow-hidden shadow-sm">
        <table class="w-full text-sm">
            <thead class="bg-slate-50 text-xs uppercase text-slate-500">
                <tr>
                    <th class="text-left px-4 py-3">#</th><th class="text-left px-4 py-3">Consultant</th>
                    <th class="text-left px-4 py-3">Amount</th><th class="text-left px-4 py-3">Pay to</th>
                    <th class="text-left px-4 py-3">Requested (UTC)</th><th class="text-left px-4 py-3">Status</th>
                </tr>
            </thead>
            <tbody>
            <?php foreach ($rows as $r): ?>
                <tr class="border-t border-slate-100 align-top">
                    <td class="px-4 py-3 text-slate-500"><?= intval($r['id']) ?></td>
                    <td class="px-4 py-3">
                        <div class="font-semibold text-slate-900"><?= htmlspecialchars($r['name']) ?></div>
                        <div class="text-xs text-slate-500"><?= htmlspecialchars($r['phone'] ?? '') ?></div>
                    </td>
                    <td class="px-4 py-3 font-bold text-slate-900">₹<?= number_format((float)$r['amount_inr'], 2) ?></td>
                    <td class="px-4 py-3">
                        <div class="text-xs uppercase text-slate-500"><?= htmlspecialchars($r['method']) ?></div>
                        <div class="font-mono text-xs text-slate-800 break-all"><?= htmlspecialchars($r['account_details']) ?></div>
                    </td>
                    <td class="px-4 py-3 text-xs text-slate-500"><?= htmlspecialchars($r['created_at']) ?></td>
                    <td class="px-4 py-3">
                        <span class="px-2 py-0.5 rounded-full text-xs font-bold <?= $badge[$r['status']] ?? '' ?>"><?= htmlspecialchars(ucfirst($r['status'])) ?></span>
                        <?php if ($r['admin_note']): ?><div class="text-xs text-slate-500 mt-1"><?= htmlspecialchars($r['admin_note']) ?></div><?php endif; ?>
                        <?php if ($r['status'] === 'pending'): ?>
                            <form method="post" class="mt-2 flex flex-col gap-1">
                                <input type="hidden" name="csrf_token" value="<?= $csrf ?>">
                                <input type="hidden" name="id" value="<?= intval($r['id']) ?>">
                                <input name="note" placeholder="Note / UTR (optional)" class="px-2 py-1 rounded border border-slate-200 text-xs">
                                <div class="flex gap-1">
                                    <button name="status" value="paid" class="px-2 py-1 rounded bg-emerald-600 text-white text-xs font-bold">Mark paid</button>
                                    <button name="status" value="rejected" class="px-2 py-1 rounded bg-white border border-red-300 text-red-600 text-xs font-bold">Reject</button>
                                </div>
                            </form>
                        <?php endif; ?>
                    </td>
                </tr>
            <?php endforeach; ?>
            <?php if (!$rows): ?>
                <tr><td colspan="6" class="px-4 py-6 text-center text-slate-500">No <?= $filter === 'all' ? '' : $filter ?> requests.</td></tr>
            <?php endif; ?>
            </tbody>
        </table>
    </div>
</div>
</body>
</html>
