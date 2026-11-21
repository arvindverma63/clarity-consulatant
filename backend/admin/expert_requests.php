<?php
require __DIR__ . '/_layout.php';

$conn  = getAdminDb();
$page  = max(1, (int)($_GET['page'] ?? 1));
$limit = 25;
$offset = ($page - 1) * $limit;

$status   = $_GET['status']   ?? '';
$category = $_GET['category'] ?? '';

// Handle status update
if ($_SERVER['REQUEST_METHOD'] === 'POST' && isset($_POST['action'])) {
    require_post_csrf();
    $id     = (int)($_POST['id'] ?? 0);
    $action = $_POST['action'];
    $note   = trim($_POST['admin_note'] ?? '');
    if ($id > 0 && in_array($action, ['contacted', 'resolved', 'closed'])) {
        try {
            $upd = $conn->prepare("UPDATE expert_requests SET status=:s, admin_note=:n WHERE id=:id");
            $upd->execute([':s' => $action, ':n' => $note ?: null, ':id' => $id]);
            flash("Request #$id marked as $action.");
        } catch (Throwable $e) {
            flash('Update failed.', 'error');
        }
    }
    redirect_back('expert_requests.php');
}

// Auto-create table
try {
    $conn->exec("CREATE TABLE IF NOT EXISTS expert_requests (
        id             INT AUTO_INCREMENT PRIMARY KEY,
        name           VARCHAR(150)  NOT NULL,
        phone          VARCHAR(15)   NOT NULL,
        email          VARCHAR(200),
        category       VARCHAR(100)  NOT NULL,
        language       VARCHAR(100),
        message        TEXT          NOT NULL,
        preferred_slot VARCHAR(100),
        status         VARCHAR(30)   NOT NULL DEFAULT 'new',
        admin_note     TEXT,
        created_at     DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
        INDEX idx_status   (status),
        INDEX idx_category (category)
    )");
} catch (Throwable $e) {}

// Build where
$where  = '1=1';
$params = [];
if ($status !== '')   { $where .= ' AND status = :st';   $params[':st'] = $status; }
if ($category !== '') { $where .= ' AND category = :cat'; $params[':cat'] = $category; }

$total = (int)$conn->prepare("SELECT COUNT(*) FROM expert_requests WHERE $where")->execute($params) ? 0 : 0;
$cntStmt = $conn->prepare("SELECT COUNT(*) FROM expert_requests WHERE $where");
$cntStmt->execute($params);
$total = (int)$cntStmt->fetchColumn();

$params[':lim'] = $limit;
$params[':off'] = $offset;
$stmt = $conn->prepare("SELECT * FROM expert_requests WHERE $where ORDER BY created_at DESC LIMIT :lim OFFSET :off");
foreach ($params as $k => $v) {
    if ($k === ':lim' || $k === ':off') $stmt->bindValue($k, $v, PDO::PARAM_INT);
    else $stmt->bindValue($k, $v);
}
$stmt->execute();
$rows = $stmt->fetchAll();

$statusColors = [
    'new'       => 'bg-teal-50 text-teal-700 border-teal-200',
    'contacted' => 'bg-blue-50 text-blue-700 border-blue-200',
    'resolved'  => 'bg-green-50 text-green-700 border-green-200',
    'closed'    => 'bg-gray-100 text-gray-500 border-gray-200',
];

admin_header('Expert Requests', 'expert_requests', 'Consultation requests from the website');
?>

<div class="flex flex-wrap gap-3 mb-6">
  <?php foreach ([''=>'All', 'new'=>'New', 'contacted'=>'Contacted', 'resolved'=>'Resolved', 'closed'=>'Closed'] as $v => $l): ?>
    <a href="?status=<?= e($v) ?>&category=<?= e($category) ?>"
       class="px-4 py-1.5 rounded-full text-sm font-semibold border transition
              <?= ($status === $v) ? 'bg-teal-600 text-white border-teal-600' : 'bg-white text-slate-600 border-slate-200 hover:border-teal-400' ?>">
      <?= e($l) ?>
    </a>
  <?php endforeach; ?>
  <select onchange="location='?status=<?= e($status) ?>&category='+this.value"
          class="ml-auto px-3 py-1.5 rounded-lg border border-slate-200 text-sm text-slate-600 bg-white">
    <option value="" <?= $category==='' ? 'selected':'' ?>>All categories</option>
    <?php foreach (['Legal','Healthcare','Finance','Technology','Career','Business','Education','Fitness','Astrology','Other'] as $c): ?>
      <option value="<?= e($c) ?>" <?= $category===$c ? 'selected':'' ?>><?= e($c) ?></option>
    <?php endforeach; ?>
  </select>
</div>

<?php if (empty($rows)): ?>
  <div class="bg-white rounded-2xl border border-slate-100 p-12 text-center text-slate-400">
    <div class="text-4xl mb-3">📭</div>
    <p class="font-semibold">No expert requests found.</p>
  </div>
<?php else: ?>
<div class="bg-white rounded-2xl border border-slate-100 overflow-hidden">
  <table class="w-full text-sm">
    <thead class="bg-slate-50 border-b border-slate-100 text-xs font-semibold text-slate-500 uppercase tracking-wide">
      <tr>
        <th class="px-5 py-3 text-left">#</th>
        <th class="px-5 py-3 text-left">Name / Contact</th>
        <th class="px-5 py-3 text-left">Category</th>
        <th class="px-5 py-3 text-left">Message</th>
        <th class="px-5 py-3 text-left">Slot</th>
        <th class="px-5 py-3 text-left">Status</th>
        <th class="px-5 py-3 text-left">Date</th>
        <th class="px-5 py-3 text-left">Actions</th>
      </tr>
    </thead>
    <tbody class="divide-y divide-slate-50">
      <?php foreach ($rows as $r): ?>
      <tr class="hover:bg-slate-50 transition">
        <td class="px-5 py-4 text-slate-400 font-mono text-xs">#<?= e($r['id']) ?></td>
        <td class="px-5 py-4">
          <div class="font-semibold text-slate-800"><?= e($r['name']) ?></div>
          <div class="text-slate-500 text-xs mt-0.5"><?= e($r['phone']) ?></div>
          <?php if ($r['email']): ?>
          <div class="text-slate-400 text-xs"><?= e($r['email']) ?></div>
          <?php endif; ?>
        </td>
        <td class="px-5 py-4">
          <span class="px-2.5 py-1 rounded-full bg-teal-50 text-teal-700 border border-teal-100 text-xs font-semibold"><?= e($r['category']) ?></span>
          <?php if ($r['language']): ?>
          <div class="text-xs text-slate-400 mt-1"><?= e($r['language']) ?></div>
          <?php endif; ?>
        </td>
        <td class="px-5 py-4 max-w-xs">
          <p class="text-slate-600 text-xs leading-relaxed line-clamp-3"><?= e($r['message']) ?></p>
          <?php if ($r['admin_note']): ?>
          <p class="mt-1 text-xs text-blue-600 italic">Note: <?= e($r['admin_note']) ?></p>
          <?php endif; ?>
        </td>
        <td class="px-5 py-4 text-xs text-slate-500"><?= e($r['preferred_slot'] ?: '—') ?></td>
        <td class="px-5 py-4">
          <?php $sc = $statusColors[$r['status']] ?? 'bg-gray-100 text-gray-500 border-gray-200'; ?>
          <span class="px-2.5 py-1 rounded-full border text-xs font-semibold <?= $sc ?>"><?= ucfirst(e($r['status'])) ?></span>
        </td>
        <td class="px-5 py-4 text-xs text-slate-400 whitespace-nowrap"><?= fmt_time($r['created_at']) ?></td>
        <td class="px-5 py-4">
          <form method="post" class="flex flex-col gap-1.5" style="min-width:160px">
            <?= csrf_field() ?>
            <input type="hidden" name="id" value="<?= e($r['id']) ?>">
            <input type="hidden" name="return_to" value="<?= e(current_page()) ?>">
            <select name="action" class="text-xs border border-slate-200 rounded-lg px-2 py-1.5 text-slate-600 bg-white">
              <option value="">Change status…</option>
              <?php foreach (['contacted','resolved','closed'] as $a): ?>
              <option value="<?= $a ?>" <?= $r['status']===$a ? 'selected':'' ?>><?= ucfirst($a) ?></option>
              <?php endforeach; ?>
            </select>
            <input type="text" name="admin_note" placeholder="Note (optional)" value="<?= e($r['admin_note'] ?? '') ?>"
                   class="text-xs border border-slate-200 rounded-lg px-2 py-1.5 text-slate-600">
            <button type="submit" class="text-xs bg-teal-600 text-white rounded-lg px-3 py-1.5 font-semibold hover:bg-teal-700 transition">Save</button>
          </form>
        </td>
      </tr>
      <?php endforeach; ?>
    </tbody>
  </table>
</div>
<?php echo pager_html($total, $page, $limit, '?status='.urlencode($status).'&category='.urlencode($category).'&'); ?>
<?php endif; ?>

<?php admin_footer(); ?>
