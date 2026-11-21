<?php
require_once __DIR__ . '/helpers/settings.php';
require_once __DIR__ . '/helpers/db.php';

AppSettings::ensureTable($conn);

function apk_info($app) {
    return [
        'filename'    => AppSettings::get("apk_{$app}_filename",    ''),
        'version'     => AppSettings::get("apk_{$app}_version",     ''),
        'size'        => AppSettings::get("apk_{$app}_size",        ''),
        'notes'       => AppSettings::get("apk_{$app}_notes",       ''),
        'uploaded_at' => AppSettings::get("apk_{$app}_uploaded_at", ''),
    ];
}

function fmt_bytes($b) {
    $b = (int)$b;
    if ($b <= 0) return '';
    if ($b < 1048576) return round($b / 1024, 1) . ' KB';
    return round($b / 1048576, 1) . ' MB';
}

function fmt_date($utc) {
    if (!$utc) return '';
    try { $d = new DateTime($utc, new DateTimeZone('UTC'));
          $d->setTimezone(new DateTimeZone('Asia/Kolkata'));
          return $d->format('d M Y'); } catch (Exception $e) { return ''; }
}

$client     = apk_info('client');
$consultant = apk_info('consultant');

$scheme  = (isset($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') ? 'https' : 'http';
$baseUrl = $scheme . '://' . $_SERVER['HTTP_HOST'];
$subPath = rtrim(dirname($_SERVER['REQUEST_URI']), '/');

function dl_url($baseUrl, $subPath, $filename) {
    return $baseUrl . $subPath . '/uploads/apk/' . rawurlencode($filename);
}

function e($v) { return htmlspecialchars((string)$v, ENT_QUOTES, 'UTF-8'); }

$apps = [
    [
        'key'   => 'client',
        'title' => 'Ank Talks',
        'sub'   => 'For users seeking expert advice',
        'color' => '#3B82F6',
        'info'  => $client,
    ],
    [
        'key'   => 'consultant',
        'title' => 'Ank Talks Consultant',
        'sub'   => 'For experts and consultants',
        'color' => '#0F766E',
        'info'  => $consultant,
    ],
];
?><!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Download — Ank Talks</title>
<script src="https://cdn.tailwindcss.com"></script>
<style>
  body { background: #0B0F19; color: #F8FAFC; font-family: system-ui, -apple-system, sans-serif; }
  .card { background: #161F30; border: 1px solid #283548; }
  .btn-dl { background: #14B8A6; }
  .btn-dl:hover { background: #0F766E; }
</style>
</head>
<body class="min-h-screen flex flex-col items-center justify-center px-4 py-12">

  <!-- Logo / header -->
  <div class="text-center mb-10">
    <div class="inline-flex items-center justify-center w-16 h-16 rounded-2xl mb-4" style="background:#14B8A6">
      <svg class="w-9 h-9 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
              d="M8 10h.01M12 10h.01M16 10h.01M9 16H5a2 2 0 01-2-2V6a2 2 0 012-2h14a2 2 0 012 2v8a2 2 0 01-2 2h-5l-5 4v-4z"/>
      </svg>
    </div>
    <h1 class="text-3xl font-bold tracking-tight text-white">Ank Talks</h1>
    <p class="mt-1.5 text-slate-400 text-sm">Download the latest app for Android</p>
  </div>

  <!-- App cards -->
  <div class="w-full max-w-2xl grid grid-cols-1 sm:grid-cols-2 gap-5">
  <?php foreach ($apps as $a):
      $info = $a['info'];
      $has  = !empty($info['filename']);
      $url  = $has ? dl_url($baseUrl, $subPath, $info['filename']) : '#';
  ?>
    <div class="card rounded-2xl p-6 flex flex-col gap-4">

      <!-- Card title -->
      <div class="flex items-center gap-3">
        <span class="inline-flex items-center justify-center w-10 h-10 rounded-xl text-white font-bold text-base shrink-0"
              style="background:<?= $a['color'] ?>">
          <?= strtoupper(substr($a['key'], 0, 1)) ?>
        </span>
        <div>
          <div class="font-semibold text-white leading-tight"><?= e($a['title']) ?></div>
          <div class="text-xs text-slate-400 mt-0.5"><?= e($a['sub']) ?></div>
        </div>
      </div>

      <?php if ($has): ?>
        <!-- Meta -->
        <div class="flex flex-wrap gap-x-4 gap-y-1 text-xs text-slate-400">
          <?php if ($info['version']): ?>
            <span>Version <span class="text-white font-medium"><?= e($info['version']) ?></span></span>
          <?php endif; ?>
          <?php if ($info['size']): ?>
            <span><?= e(fmt_bytes($info['size'])) ?></span>
          <?php endif; ?>
          <?php if ($info['uploaded_at']): ?>
            <span>Updated <?= e(fmt_date($info['uploaded_at'])) ?></span>
          <?php endif; ?>
        </div>

        <?php if ($info['notes']): ?>
        <p class="text-xs text-slate-400 leading-relaxed whitespace-pre-line border-t border-slate-700 pt-3">
          <?= e($info['notes']) ?>
        </p>
        <?php endif; ?>

        <!-- Download button -->
        <a href="<?= e($url) ?>" download
           class="btn-dl mt-auto inline-flex items-center justify-center gap-2 h-11 rounded-xl text-sm font-semibold text-white transition-colors">
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                  d="M4 16v1a3 3 0 003 3h10a3 3 0 003-3v-1m-4-4l-4 4m0 0l-4-4m4 4V4"/>
          </svg>
          Download APK
        </a>

      <?php else: ?>
        <div class="flex-1 flex flex-col items-center justify-center py-6 text-center text-slate-500 text-sm border-2 border-dashed border-slate-700 rounded-xl">
          <svg class="w-8 h-8 mb-2 text-slate-700" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="1.5"
                  d="M20 7l-8-4-8 4m16 0l-8 4m8-4v10l-8 4m0-10L4 7m8 4v10"/>
          </svg>
          Not yet available
        </div>
      <?php endif; ?>

    </div>
  <?php endforeach; ?>
  </div>

  <!-- Footer -->
  <p class="mt-10 text-xs text-slate-600 text-center">
    &copy; <?= date('Y') ?> Ank Talks &middot; Android APK &middot; v<?= e($client['version'] ?: '—') ?> / <?= e($consultant['version'] ?: '—') ?>
  </p>

</body>
</html>
