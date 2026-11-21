<?php
/**
 * Admin › Call Screenshots
 * Browse auto-captured moderation screenshots grouped by session.
 */
require __DIR__ . '/_layout.php';

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

// Ensure table exists
try {
    $conn->exec("CREATE TABLE IF NOT EXISTS call_screenshots (
        id INT AUTO_INCREMENT PRIMARY KEY,
        room_id VARCHAR(100) NOT NULL,
        user_id INT NOT NULL,
        file_path VARCHAR(255) NOT NULL,
        captured_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
        INDEX idx_room (room_id),
        INDEX idx_captured (captured_at)
    )");
} catch (Throwable $e) {}

$roomFilter = trim($_GET['room'] ?? '');
$search     = trim($_GET['q'] ?? '');

// ── Paginate by session when no room selected ──────────────────────────────
if (!$roomFilter) {
    [$perPage, $offset, $page] = paginate(20);

    $where = '';
    $params = [];
    if ($search !== '') {
        $where = 'WHERE room_id LIKE :q';
        $params[':q'] = '%' . $search . '%';
    }

    $totalStmt = $conn->prepare("SELECT COUNT(DISTINCT room_id) FROM call_screenshots $where");
    $totalStmt->execute($params);
    $total = (int)$totalStmt->fetchColumn();

    $params[':limit']  = $perPage;
    $params[':offset'] = $offset;
    $rows = $conn->prepare("
        SELECT room_id,
               COUNT(*) AS shot_count,
               MIN(captured_at) AS first_at,
               MAX(captured_at) AS last_at
        FROM call_screenshots $where
        GROUP BY room_id
        ORDER BY last_at DESC
        LIMIT :limit OFFSET :offset
    ");
    $rows->bindValue(':limit',  $perPage, PDO::PARAM_INT);
    $rows->bindValue(':offset', $offset,  PDO::PARAM_INT);
    if ($search !== '') $rows->bindValue(':q', '%' . $search . '%');
    $rows->execute();
    $sessions = $rows->fetchAll();

    admin_header('Call Screenshots', 'call_screenshots', 'Auto-captured moderation frames');
?>
<div class="p-6 space-y-5">

  <!-- Filter bar -->
  <form method="get" class="flex flex-wrap gap-3 items-center">
    <input name="q" value="<?= e($search) ?>" placeholder="Search room ID…"
           class="h-9 pl-3 pr-4 rounded-lg border border-slate-200 bg-white text-sm w-56 focus:outline-none focus:ring-2 focus:ring-brand-500">
    <button class="h-9 px-4 rounded-lg bg-brand-600 text-white text-sm font-medium hover:bg-brand-700">Search</button>
    <?php if ($search): ?><a href="call_screenshots.php" class="h-9 px-3 rounded-lg border text-sm text-slate-600 hover:bg-slate-50 inline-flex items-center">Clear</a><?php endif; ?>
  </form>

  <?php if (empty($sessions)): ?>
    <div class="text-slate-400 text-sm py-12 text-center">No screenshots captured yet.</div>
  <?php else: ?>
  <div class="bg-white rounded-xl border border-slate-200 overflow-hidden">
    <table class="w-full text-sm">
      <thead class="bg-slate-50 border-b border-slate-200">
        <tr>
          <th class="px-5 py-3 text-left font-semibold text-slate-600">Room ID</th>
          <th class="px-4 py-3 text-left font-semibold text-slate-600">Screenshots</th>
          <th class="px-4 py-3 text-left font-semibold text-slate-600">First Capture</th>
          <th class="px-4 py-3 text-left font-semibold text-slate-600">Last Capture</th>
          <th class="px-4 py-3"></th>
        </tr>
      </thead>
      <tbody class="divide-y divide-slate-100">
        <?php foreach ($sessions as $s): ?>
        <tr class="table-row">
          <td class="px-5 py-3 font-mono text-xs text-slate-700"><?= e($s['room_id']) ?></td>
          <td class="px-4 py-3"><?= badge($s['shot_count'] . ' frames', 'teal') ?></td>
          <td class="px-4 py-3 text-slate-500"><?= fmt_time($s['first_at']) ?></td>
          <td class="px-4 py-3 text-slate-500"><?= fmt_time($s['last_at']) ?></td>
          <td class="px-4 py-3 text-right">
            <a href="?room=<?= urlencode($s['room_id']) ?>"
               class="inline-flex items-center gap-1 text-brand-600 hover:underline text-xs font-medium">
              <?= icon('video', 'w-3.5 h-3.5') ?> View frames
            </a>
          </td>
        </tr>
        <?php endforeach; ?>
      </tbody>
    </table>
    <?= pager_html($page, $perPage, $total, true) ?>
  </div>
  <?php endif; ?>
</div>
<?php

} else {
    // ── Single session: show screenshot grid ──────────────────────────────
    $baseUrl = (isset($_SERVER['HTTPS']) && $_SERVER['HTTPS'] === 'on' ? 'https' : 'http')
             . '://' . ($_SERVER['HTTP_HOST'] ?? 'localhost');
    // Determine backend sub-path
    $scriptDir = str_replace('\\', '/', dirname($_SERVER['SCRIPT_FILENAME'] ?? ''));
    $docRoot   = str_replace('\\', '/', $_SERVER['DOCUMENT_ROOT'] ?? '');
    $subPath   = '';
    if ($docRoot && strpos($scriptDir, $docRoot) === 0) {
        $subPath = rtrim(str_replace($docRoot, '', dirname(dirname($scriptDir))), '/');
    }

    [$perPage, $offset, $page] = paginate(60);

    $totalStmt = $conn->prepare("SELECT COUNT(*) FROM call_screenshots WHERE room_id = :r");
    $totalStmt->execute([':r' => $roomFilter]);
    $total = (int)$totalStmt->fetchColumn();

    $shots = $conn->prepare("
        SELECT cs.*, u.name AS user_name
        FROM call_screenshots cs
        LEFT JOIN users u ON u.id = cs.user_id
        WHERE cs.room_id = :r
        ORDER BY cs.captured_at ASC
        LIMIT :lim OFFSET :off
    ");
    $shots->bindValue(':r',   $roomFilter);
    $shots->bindValue(':lim', $perPage,  PDO::PARAM_INT);
    $shots->bindValue(':off', $offset,   PDO::PARAM_INT);
    $shots->execute();
    $frames = $shots->fetchAll();

    admin_header('Screenshots: ' . $roomFilter, 'call_screenshots', 'Session moderation frames');
?>
<div class="p-6 space-y-5">
  <div class="flex items-center gap-3">
    <a href="call_screenshots.php" class="inline-flex items-center gap-1.5 text-sm text-slate-500 hover:text-slate-800">
      <?= icon('chevron-left', 'w-4 h-4') ?> All sessions
    </a>
    <span class="text-slate-300">|</span>
    <span class="font-mono text-xs text-slate-600"><?= e($roomFilter) ?></span>
    <?= badge($total . ' frames', 'teal') ?>
  </div>

  <?php if (empty($frames)): ?>
    <div class="text-slate-400 text-sm py-12 text-center">No screenshots for this session.</div>
  <?php else: ?>
  <div class="grid grid-cols-2 sm:grid-cols-3 md:grid-cols-4 lg:grid-cols-5 xl:grid-cols-6 gap-3">
    <?php foreach ($frames as $f):
        $imgUrl = $baseUrl . $subPath . '/' . ltrim($f['file_path'], '/');
    ?>
    <div class="bg-white rounded-lg border border-slate-200 overflow-hidden group">
      <a href="<?= e($imgUrl) ?>" target="_blank" class="block aspect-video bg-slate-100 overflow-hidden">
        <img src="<?= e($imgUrl) ?>" alt="Frame" loading="lazy"
             class="w-full h-full object-cover group-hover:scale-105 transition-transform duration-150"
             onerror="this.parentElement.innerHTML='<div class=\'flex items-center justify-center h-full text-slate-400 text-xs\'>No preview</div>'">
      </a>
      <div class="px-2 py-1.5 space-y-0.5">
        <div class="text-[11px] font-medium text-slate-700 truncate"><?= e($f['user_name'] ?? 'User #' . $f['user_id']) ?></div>
        <div class="text-[10px] text-slate-400"><?= fmt_time($f['captured_at'], 'H:i:s') ?></div>
      </div>
    </div>
    <?php endforeach; ?>
  </div>
  <?= pager_html($page, $perPage, $total) ?>
  <?php endif; ?>
</div>
<?php
}

admin_footer();
