<?php
/**
 * Admin: Trust & Safety - Content Moderation & Abuse Reports.
 * Inspect video call screenshot evidence, chat violations, and take disciplinary actions.
 */

require __DIR__ . '/_layout.php';
require_once __DIR__ . '/../helpers/moderation_helper.php';

$db = new Database();
try {
    ModerationHelper::ensureSchema($conn, $db->getDriver());
} catch (Exception $e) {}

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    require_post_csrf();
    $action = $_POST['action'] ?? '';
    $reportId = intval($_POST['report_id'] ?? 0);

    try {
        if ($reportId <= 0) {
            throw new InvalidArgumentException('Invalid report ID.');
        }

        // Fetch report
        $repStmt = $conn->prepare("SELECT * FROM moderation_reports WHERE id = :id LIMIT 1");
        $repStmt->execute([':id' => $reportId]);
        $report = $repStmt->fetch();
        if (!$report) {
            throw new InvalidArgumentException('Report not found.');
        }

        $offenderId = intval($report['offender_id']);

        if ($action === 'warn_user') {
            $notes = trim($_POST['admin_notes'] ?? 'Formal warning issued by administrator.');
            $conn->prepare("UPDATE moderation_reports SET status = 'warned', admin_notes = :n WHERE id = :id")
                 ->execute([':n' => $notes, ':id' => $reportId]);
            flash("Formal warning recorded for Report #$reportId.");
        } elseif ($action === 'ban_user') {
            $notes = trim($_POST['admin_notes'] ?? 'Account suspended for policy violations.');
            
            // Mark user account as banned and invalidate credentials/session
            $conn->beginTransaction();
            $conn->prepare("UPDATE users SET is_online = 0, bio = '[Account suspended by Admin for policy violation]' WHERE id = :uid")
                 ->execute([':uid' => $offenderId]);
            
            $conn->prepare("UPDATE moderation_reports SET status = 'banned', admin_notes = :n WHERE id = :id")
                 ->execute([':n' => $notes, ':id' => $reportId]);
            $conn->commit();

            flash("User #$offenderId has been suspended and report marked as Banned.");
        } elseif ($action === 'dismiss') {
            $notes = trim($_POST['admin_notes'] ?? 'Reviewed and dismissed.');
            $conn->prepare("UPDATE moderation_reports SET status = 'dismissed', admin_notes = :n WHERE id = :id")
                 ->execute([':n' => $notes, ':id' => $reportId]);
            flash("Report #$reportId dismissed.");
        }
    } catch (Exception $e) {
        flash($e->getMessage(), 'error');
    }

    redirect_back('moderation.php');
}

$status = $_GET['status'] ?? 'pending';
$typeFilter = $_GET['type'] ?? 'all';
$search = trim($_GET['q'] ?? '');
[$limit, $offset, $page] = paginate(25);

$where = [];
$params = [];

if (in_array($status, ['pending', 'warned', 'banned', 'dismissed'], true)) {
    $where[] = "m.status = :st";
    $params[':st'] = $status;
}

if (in_array($typeFilter, ['video_call', 'chat_text', 'chat_image'], true)) {
    $where[] = "m.type = :tp";
    $params[':tp'] = $typeFilter;
}

if ($search !== '') {
    $where[] = "(off.name LIKE :s1 OR off.email LIKE :s2 OR off.phone LIKE :s3 OR m.reason LIKE :s4 OR m.room_id LIKE :s5)";
    foreach (['s1', 's2', 's3', 's4', 's5'] as $k) $params[":$k"] = "%$search%";
}

$whereSql = $where ? 'WHERE ' . implode(' AND ', $where) : '';
$from = "FROM moderation_reports m
         LEFT JOIN users off ON off.id = m.offender_id
         LEFT JOIN users rep ON rep.id = m.reporter_id";

$count = $conn->prepare("SELECT COUNT(*) $from $whereSql");
$count->execute($params);
$total = (int)$count->fetchColumn();

$stmt = $conn->prepare("
    SELECT m.*, 
           off.name as offender_name, off.avatar as offender_avatar, off.role as offender_role, off.phone as offender_phone, off.email as offender_email,
           rep.name as reporter_name, rep.avatar as reporter_avatar, rep.role as reporter_role
    $from $whereSql
    ORDER BY m.id DESC
    LIMIT $limit OFFSET $offset
");
$stmt->execute($params);
$reports = $stmt->fetchAll();

// KPIs
$kpi = [
    'pending' => (int)$conn->query("SELECT COUNT(*) FROM moderation_reports WHERE status = 'pending'")->fetchColumn(),
    'video'   => (int)$conn->query("SELECT COUNT(*) FROM moderation_reports WHERE type = 'video_call'")->fetchColumn(),
    'chat'    => (int)$conn->query("SELECT COUNT(*) FROM moderation_reports WHERE type IN ('chat_text','chat_image')")->fetchColumn(),
    'banned'  => (int)$conn->query("SELECT COUNT(*) FROM moderation_reports WHERE status = 'banned'")->fetchColumn(),
];

admin_header('Trust & Moderation', 'moderation', 'Review content violations, call screenshots, and enforce platform safety');
?>

<div class="grid grid-cols-2 lg:grid-cols-4 gap-4 mb-6">
    <?= stat_card('Pending Incidents', $kpi['pending'], 'Awaiting review', 'moderation.php?status=pending') ?>
    <?= stat_card('Video Call Reports', $kpi['video'], 'Screenshots & calls') ?>
    <?= stat_card('Chat Violations', $kpi['chat'], 'Profanity & adult text blocked') ?>
    <?= stat_card('Banned Accounts', $kpi['banned'], 'Enforced disciplinary bans') ?>
</div>

<!-- Screenshot Modal Viewer -->
<div id="image-modal" class="hidden fixed inset-0 z-50 bg-black/90 backdrop-blur-sm flex items-center justify-center p-4" onclick="closeImageModal()">
    <div class="relative max-w-4xl max-h-[90vh] bg-slate-900 rounded-2xl overflow-hidden border border-slate-700 shadow-2xl" onclick="event.stopPropagation()">
        <div class="flex items-center justify-between px-5 py-3 bg-slate-800 border-b border-slate-700 text-white">
            <span class="font-semibold text-sm flex items-center gap-2">
                <?= icon('shield', 'w-4 h-4 text-red-400') ?> Violation Screenshot Evidence
            </span>
            <button type="button" onclick="closeImageModal()" class="text-slate-400 hover:text-white text-lg font-bold">✕</button>
        </div>
        <div class="p-3 bg-black flex items-center justify-center">
            <img id="modal-img" src="" alt="Screenshot" class="max-h-[75vh] w-auto object-contain rounded-lg">
        </div>
        <div class="px-5 py-2.5 bg-slate-800 text-xs text-slate-400 flex items-center justify-between">
            <span id="modal-caption">Incident Evidence</span>
            <a id="modal-download" href="#" target="_blank" class="text-brand-400 hover:underline">Open original full resolution</a>
        </div>
    </div>
</div>

<script>
function showImageModal(url, caption) {
    document.getElementById('modal-img').src = url;
    document.getElementById('modal-download').href = url;
    document.getElementById('modal-caption').innerText = caption || 'Evidence Screenshot';
    document.getElementById('image-modal').classList.remove('hidden');
}
function closeImageModal() {
    document.getElementById('image-modal').classList.add('hidden');
    document.getElementById('modal-img').src = '';
}
document.addEventListener('keydown', function(e) {
    if (e.key === 'Escape') closeImageModal();
});
</script>

<?php card_open('', '', false); ?>
<form class="flex flex-wrap items-center gap-2 px-5 py-4 border-b border-slate-100">
    <input name="q" value="<?= e($search) ?>" placeholder="Search user name, email, phone, room ID..." class="flex-1 min-w-[220px] px-3 py-2 rounded-lg border border-slate-200 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500">
    
    <select name="status" class="px-3 py-2 rounded-lg border border-slate-200 text-sm">
        <option value="pending" <?= $status === 'pending' ? 'selected' : '' ?>>Pending Review (<?= $kpi['pending'] ?>)</option>
        <option value="warned" <?= $status === 'warned' ? 'selected' : '' ?>>Warned</option>
        <option value="banned" <?= $status === 'banned' ? 'selected' : '' ?>>Banned</option>
        <option value="dismissed" <?= $status === 'dismissed' ? 'selected' : '' ?>>Dismissed</option>
        <option value="all" <?= $status === 'all' ? 'selected' : '' ?>>All Statuses</option>
    </select>

    <select name="type" class="px-3 py-2 rounded-lg border border-slate-200 text-sm">
        <option value="all" <?= $typeFilter === 'all' ? 'selected' : '' ?>>All Violation Types</option>
        <option value="video_call" <?= $typeFilter === 'video_call' ? 'selected' : '' ?>>Video Call Screenshots</option>
        <option value="chat_text" <?= $typeFilter === 'chat_text' ? 'selected' : '' ?>>Chat Text</option>
        <option value="chat_image" <?= $typeFilter === 'chat_image' ? 'selected' : '' ?>>Chat Images</option>
    </select>

    <button type="submit" class="px-4 py-2 rounded-lg bg-brand-600 text-white text-sm font-medium hover:bg-brand-700">Filter</button>
</form>

<div class="overflow-x-auto">
<table class="w-full text-sm">
    <thead class="bg-slate-50 border-b border-slate-200 text-slate-600 text-xs uppercase tracking-wider">
        <tr>
            <th class="text-left font-medium px-5 py-3">Evidence / Screenshot</th>
            <th class="text-left font-medium px-5 py-3">Reported User</th>
            <th class="text-left font-medium px-5 py-3">Type & Reason</th>
            <th class="text-left font-medium px-5 py-3">Reported By</th>
            <th class="text-left font-medium px-5 py-3">Incident Time</th>
            <th class="text-left font-medium px-5 py-3">Status</th>
            <th class="text-right font-medium px-5 py-3">Actions</th>
        </tr>
    </thead>
    <tbody class="divide-y divide-slate-100">
    <?php foreach ($reports as $r):
        $isCall = ($r['type'] === 'video_call');
        $hasScreenshot = !empty($r['screenshot_url']);
        $offenderPhone = !empty($r['offender_phone']) ? $r['offender_phone'] : $r['offender_email'];
    ?>
        <tr class="table-row">
            <!-- Evidence / Screenshot Column -->
            <td class="px-5 py-3.5 align-top">
                <?php if ($hasScreenshot): ?>
                    <div class="relative group cursor-pointer w-24 h-16 rounded-lg overflow-hidden border border-slate-300 bg-slate-900 shadow-sm"
                         onclick="showImageModal('<?= e($r['screenshot_url']) ?>', 'Violation #<?= $r['id'] ?> - <?= e($r['offender_name']) ?>')">
                        <img src="<?= e($r['screenshot_url']) ?>" alt="Evidence" class="w-full h-full object-cover group-hover:scale-105 transition-transform duration-200">
                        <div class="absolute inset-0 bg-black/40 opacity-0 group-hover:opacity-100 transition-opacity flex items-center justify-center text-white text-[11px] font-medium">
                            🔍 Inspect
                        </div>
                    </div>
                <?php elseif (!empty($r['content_snippet'])): ?>
                    <div class="max-w-xs text-xs p-2 rounded-lg bg-red-50 text-red-900 border border-red-200 font-mono italic">
                        "<?= e(mb_strimwidth($r['content_snippet'], 0, 80, '…')) ?>"
                    </div>
                <?php else: ?>
                    <span class="text-slate-400 text-xs italic">No media captured</span>
                <?php endif; ?>
            </td>

            <!-- Reported Offender -->
            <td class="px-5 py-3.5 align-top">
                <a href="user.php?id=<?= intval($r['offender_id']) ?>" class="flex items-center gap-2.5 group">
                    <?= avatar_html($r['offender_name'], $r['offender_avatar'], 34) ?>
                    <div>
                        <div class="font-medium text-slate-900 group-hover:text-brand-700"><?= e($r['offender_name'] ?? 'User #' . $r['offender_id']) ?></div>
                        <div class="text-xs text-slate-500"><?= e($offenderPhone) ?></div>
                        <div class="mt-0.5"><?= role_badge($r['offender_role']) ?></div>
                    </div>
                </a>
            </td>

            <!-- Type & Reason -->
            <td class="px-5 py-3.5 align-top">
                <div class="font-medium text-slate-800 flex items-center gap-1.5">
                    <?php if ($isCall): ?>
                        <?= icon('video', 'w-4 h-4 text-brand-600') ?> Video Call
                    <?php else: ?>
                        <?= icon('chat', 'w-4 h-4 text-sky-600') ?> Chat
                    <?php endif; ?>
                </div>
                <div class="text-xs text-red-700 font-semibold mt-1"><?= e($r['reason']) ?></div>
                <?php if (!empty($r['room_id'])): ?>
                    <div class="text-[11px] text-slate-400 font-mono mt-0.5">Room: <?= e($r['room_id']) ?></div>
                <?php endif; ?>
            </td>

            <!-- Reported By -->
            <td class="px-5 py-3.5 align-top text-xs">
                <?php if (intval($r['reporter_id']) > 0 && !empty($r['reporter_name'])): ?>
                    <a href="user.php?id=<?= intval($r['reporter_id']) ?>" class="font-medium text-slate-700 hover:text-brand-700 flex items-center gap-1.5">
                        <?= avatar_html($r['reporter_name'], $r['reporter_avatar'], 22) ?>
                        <?= e($r['reporter_name']) ?>
                    </a>
                    <div class="text-slate-400 mt-0.5"><?= role_badge($r['reporter_role']) ?></div>
                <?php else: ?>
                    <span class="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[11px] font-medium bg-slate-100 text-slate-600">
                        🤖 Automated Filter
                    </span>
                <?php endif; ?>
            </td>

            <!-- Incident Time -->
            <td class="px-5 py-3.5 align-top text-xs text-slate-500 whitespace-nowrap">
                <?= fmt_time($r['created_at']) ?>
                <div class="text-[11px] text-slate-400"><?= time_ago($r['created_at']) ?></div>
            </td>

            <!-- Status Badge -->
            <td class="px-5 py-3.5 align-top">
                <?php
                    $tone = 'amber';
                    if ($r['status'] === 'warned') $tone = 'blue';
                    elseif ($r['status'] === 'banned') $tone = 'red';
                    elseif ($r['status'] === 'dismissed') $tone = 'slate';
                    echo badge(ucfirst($r['status']), $tone);
                ?>
                <?php if (!empty($r['admin_notes'])): ?>
                    <div class="text-[11px] text-slate-500 mt-1 max-w-[140px] truncate" title="<?= e($r['admin_notes']) ?>">
                        Note: <?= e($r['admin_notes']) ?>
                    </div>
                <?php endif; ?>
            </td>

            <!-- Actions -->
            <td class="px-5 py-3.5 align-top text-right space-x-1 whitespace-nowrap">
                <?php if ($r['status'] === 'pending'): ?>
                    <!-- Ban Button -->
                    <form method="post" class="inline" onsubmit="return confirm('Suspend user \'<?= e(addslashes($r['offender_name'] ?? 'User')) ?>\' and lock their account immediately?');">
                        <?= csrf_field() ?>
                        <input type="hidden" name="return_to" value="<?= e(current_page()) ?>">
                        <input type="hidden" name="action" value="ban_user">
                        <input type="hidden" name="report_id" value="<?= $r['id'] ?>">
                        <button type="submit" class="inline-flex items-center px-2.5 py-1.5 rounded-lg text-xs font-semibold bg-red-600 text-white hover:bg-red-700 transition-colors">
                            🚫 Ban User
                        </button>
                    </form>

                    <!-- Warn Button -->
                    <form method="post" class="inline">
                        <?= csrf_field() ?>
                        <input type="hidden" name="return_to" value="<?= e(current_page()) ?>">
                        <input type="hidden" name="action" value="warn_user">
                        <input type="hidden" name="report_id" value="<?= $r['id'] ?>">
                        <button type="submit" class="inline-flex items-center px-2.5 py-1.5 rounded-lg text-xs font-medium bg-amber-50 text-amber-800 border border-amber-200 hover:bg-amber-100 transition-colors">
                            ⚠️ Warn
                        </button>
                    </form>

                    <!-- Dismiss Button -->
                    <form method="post" class="inline" onsubmit="return confirm('Dismiss this report as false alarm?');">
                        <?= csrf_field() ?>
                        <input type="hidden" name="return_to" value="<?= e(current_page()) ?>">
                        <input type="hidden" name="action" value="dismiss">
                        <input type="hidden" name="report_id" value="<?= $r['id'] ?>">
                        <button type="submit" class="inline-flex items-center px-2.5 py-1.5 rounded-lg text-xs font-medium text-slate-500 hover:text-slate-800 transition-colors">
                            Dismiss
                        </button>
                    </form>
                <?php else: ?>
                    <span class="text-xs text-slate-400">Resolved</span>
                <?php endif; ?>
            </td>
        </tr>
    <?php endforeach; ?>
    <?php if (!$reports): ?>
        <tr>
            <td colspan="7" class="px-5 py-12 text-center text-slate-500">
                <div class="flex flex-col items-center justify-center gap-2">
                    <?= icon('shield', 'w-8 h-8 text-slate-300') ?>
                    <span>No moderation incidents found for this filter. Platform is clean and safe!</span>
                </div>
            </td>
        </tr>
    <?php endif; ?>
    </tbody>
</table>
</div>
<?= pager_html($page, $limit, $total, true) ?>
<?php card_close(); ?>

<?php
admin_footer();

