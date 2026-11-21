<?php
require __DIR__ . '/_layout.php';
require_once __DIR__ . '/../helpers/settings.php';

$apkDir  = __DIR__ . '/../uploads/apk/';
$scheme  = (isset($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') ? 'https' : 'http';
$baseUrl = $scheme . '://' . $_SERVER['HTTP_HOST'];
$subPath = rtrim(dirname(dirname($_SERVER['REQUEST_URI'])), '/');
$dlPage  = $baseUrl . $subPath . '/download.php';

AppSettings::ensureTable($conn);

/* ── Handle upload ─────────────────────────────────────────────────────── */
if ($_SERVER['REQUEST_METHOD'] === 'POST' && !isset($_POST['delete_app'])) {
    require_post_csrf();

    $app   = in_array($_POST['app'] ?? '', ['client', 'consultant'], true) ? $_POST['app'] : null;
    $ver   = trim($_POST['version'] ?? '');
    $notes = trim($_POST['notes'] ?? '');
    $file  = $_FILES['apk_file'] ?? null;

    if (!$app) { flash('Invalid app type.', 'error'); header('Location: apk.php'); exit; }

    if ($file && $file['error'] === UPLOAD_ERR_OK) {
        $ext = strtolower(pathinfo($file['name'], PATHINFO_EXTENSION));
        if ($ext !== 'apk') {
            flash('Only .apk files are allowed.', 'error');
            header('Location: apk.php'); exit;
        }

        if (!is_dir($apkDir)) mkdir($apkDir, 0755, true);

        // Delete old file
        $oldName = AppSettings::get("apk_{$app}_filename");
        if ($oldName && file_exists($apkDir . $oldName)) @unlink($apkDir . $oldName);

        $safeName = "anktalk-{$app}-" . preg_replace('/[^a-zA-Z0-9._-]/', '', $ver ?: date('Ymd')) . ".apk";
        if (!move_uploaded_file($file['tmp_name'], $apkDir . $safeName)) {
            flash('File upload failed — check server write permissions.', 'error');
            header('Location: apk.php'); exit;
        }

        AppSettings::set($conn, "apk_{$app}_filename",    $safeName);
        AppSettings::set($conn, "apk_{$app}_version",     $ver);
        AppSettings::set($conn, "apk_{$app}_size",        (string)$file['size']);
        AppSettings::set($conn, "apk_{$app}_notes",       $notes);
        AppSettings::set($conn, "apk_{$app}_uploaded_at", date('Y-m-d H:i:s'));

        flash(($app === 'client' ? 'Client' : 'Consultant') . ' APK uploaded successfully.', 'success');
    } else {
        flash('No file received or upload error (code ' . ($file['error'] ?? '?') . ').', 'error');
    }
    header('Location: apk.php'); exit;
}

/* ── Handle delete ─────────────────────────────────────────────────────── */
if ($_SERVER['REQUEST_METHOD'] === 'POST' && isset($_POST['delete_app'])) {
    require_post_csrf();
    $app = in_array($_POST['delete_app'], ['client', 'consultant'], true) ? $_POST['delete_app'] : null;
    if ($app) {
        $oldName = AppSettings::get("apk_{$app}_filename");
        if ($oldName && file_exists($apkDir . $oldName)) @unlink($apkDir . $oldName);
        foreach (['filename','version','size','notes','uploaded_at'] as $k)
            AppSettings::set($conn, "apk_{$app}_{$k}", '');
        flash(ucfirst($app) . ' APK removed.', 'success');
    }
    header('Location: apk.php'); exit;
}

/* ── Helpers ───────────────────────────────────────────────────────────── */
function apk_info($app) {
    return [
        'filename'    => AppSettings::get("apk_{$app}_filename",    ''),
        'version'     => AppSettings::get("apk_{$app}_version",     ''),
        'size'        => AppSettings::get("apk_{$app}_size",        ''),
        'notes'       => AppSettings::get("apk_{$app}_notes",       ''),
        'uploaded_at' => AppSettings::get("apk_{$app}_uploaded_at", ''),
    ];
}

function fmt_bytes($bytes) {
    $b = (int)$bytes;
    if ($b <= 0) return '—';
    if ($b < 1048576) return round($b / 1024, 1) . ' KB';
    return round($b / 1048576, 1) . ' MB';
}

$client     = apk_info('client');
$consultant = apk_info('consultant');

admin_header('APK Distribution', 'apk', 'Upload and manage app installers',
    '<a href="' . e($dlPage) . '" target="_blank"
        class="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-slate-200 bg-white text-sm text-slate-600 hover:bg-slate-50">'
     . icon('link', 'w-4 h-4') . ' View download page</a>');
?>

<!-- Download page URL banner -->
<div class="mb-6 flex flex-wrap items-center gap-3 px-4 py-3 rounded-xl bg-teal-50 border border-teal-200 text-sm text-teal-800">
    <?= icon('link', 'w-4 h-4 shrink-0') ?>
    <span class="font-medium">Public download page:</span>
    <a href="<?= e($dlPage) ?>" target="_blank" class="font-mono hover:underline break-all"><?= e($dlPage) ?></a>
    <button onclick="navigator.clipboard.writeText(<?= json_encode($dlPage) ?>);this.textContent='Copied!';setTimeout(()=>this.textContent='Copy link',1500)"
            class="ml-auto shrink-0 px-2.5 py-1 rounded-md bg-teal-100 hover:bg-teal-200 text-xs font-semibold">Copy link</button>
</div>

<div class="grid grid-cols-1 lg:grid-cols-2 gap-6">

<?php foreach ([
    ['client',     'Client App',     'End-users download this',  '#3B82F6'],
    ['consultant', 'Consultant App', 'Experts download this',    '#0F766E'],
] as [$app, $label, $sub, $color]):
    $info = ($app === 'client') ? $client : $consultant;
    $has  = !empty($info['filename']);
    $dlLink = $baseUrl . $subPath . '/uploads/apk/' . rawurlencode($info['filename']);
?>
<section class="bg-white border border-slate-200 rounded-xl overflow-hidden flex flex-col">

    <!-- Card header -->
    <div class="flex items-center gap-3 px-5 py-4 border-b border-slate-100">
        <span class="inline-flex items-center justify-center w-9 h-9 rounded-lg text-white font-bold text-sm shrink-0"
              style="background:<?= $color ?>">
            <?= strtoupper(substr($label, 0, 1)) ?>
        </span>
        <div class="flex-1 min-w-0">
            <div class="font-semibold text-slate-900"><?= e($label) ?></div>
            <div class="text-xs text-slate-500"><?= e($sub) ?></div>
        </div>
        <?php if ($has): ?>
            <span class="inline-flex items-center gap-1 px-2.5 py-1 rounded-full text-xs font-semibold bg-emerald-50 text-emerald-700">
                <?= icon('check', 'w-3 h-3') ?> Live
            </span>
        <?php else: ?>
            <span class="px-2.5 py-1 rounded-full text-xs font-semibold bg-slate-100 text-slate-500">No APK</span>
        <?php endif; ?>
    </div>

    <div class="p-5 space-y-4 flex-1 flex flex-col">

        <!-- Current APK info -->
        <?php if ($has): ?>
        <div class="rounded-xl bg-slate-50 border border-slate-200 p-4 space-y-2.5">
            <div class="flex items-start justify-between gap-3 flex-wrap">
                <code class="text-xs text-slate-700 font-mono break-all"><?= e($info['filename']) ?></code>
                <span class="text-xs text-slate-500 shrink-0"><?= fmt_bytes($info['size']) ?></span>
            </div>
            <?php if ($info['version']): ?>
            <div class="flex items-center gap-2 text-sm">
                <span class="text-slate-500">Version</span>
                <span class="font-semibold text-slate-800"><?= e($info['version']) ?></span>
            </div>
            <?php endif; ?>
            <?php if ($info['notes']): ?>
            <p class="text-xs text-slate-600 leading-relaxed whitespace-pre-line"><?= e($info['notes']) ?></p>
            <?php endif; ?>
            <p class="text-xs text-slate-400">Uploaded <?= fmt_time($info['uploaded_at']) ?></p>
            <div class="flex flex-wrap gap-2 pt-1">
                <a href="<?= e($dlLink) ?>" download
                   class="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg bg-teal-600 text-white text-xs font-semibold hover:bg-teal-700 transition-colors">
                    <?= icon('download', 'w-3.5 h-3.5') ?> Download APK
                </a>
                <a href="<?= e($dlPage) ?>" target="_blank"
                   class="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-slate-200 text-xs font-semibold text-slate-600 hover:bg-slate-50 transition-colors">
                    <?= icon('link', 'w-3.5 h-3.5') ?> Public page
                </a>
            </div>
        </div>
        <?php else: ?>
        <div class="rounded-xl bg-slate-50 border border-dashed border-slate-300 p-8 text-center text-sm text-slate-400">
            <?= icon('upload', 'w-8 h-8 mx-auto mb-2 text-slate-300') ?>
            No APK uploaded yet
        </div>
        <?php endif; ?>

        <!-- Upload form -->
        <form method="post" enctype="multipart/form-data" class="space-y-3 mt-auto">
            <?= csrf_field() ?>
            <input type="hidden" name="app" value="<?= $app ?>">

            <div>
                <label class="block text-xs font-semibold text-slate-700 mb-1.5">
                    APK File <span class="text-red-500">*</span>
                </label>
                <input type="file" name="apk_file" accept=".apk" required
                       class="block w-full text-sm text-slate-700 border border-slate-200 rounded-lg p-1.5
                              file:mr-3 file:py-1.5 file:px-3 file:rounded-lg file:border-0
                              file:bg-teal-50 file:text-teal-700 file:text-xs file:font-semibold hover:file:bg-teal-100">
            </div>

            <div class="grid grid-cols-2 gap-3">
                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Version</label>
                    <input type="text" name="version" value="<?= e($info['version']) ?>" placeholder="e.g. 1.2.0"
                           class="w-full h-9 px-3 rounded-lg border border-slate-200 text-sm focus:outline-none focus:ring-2 focus:ring-teal-500">
                </div>
                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Size hint</label>
                    <div class="h-9 px-3 rounded-lg border border-slate-200 bg-slate-50 text-xs text-slate-400 flex items-center">
                        Auto-detected on upload
                    </div>
                </div>
            </div>

            <div>
                <label class="block text-xs font-semibold text-slate-700 mb-1.5">Release notes</label>
                <textarea name="notes" rows="2" placeholder="Bug fixes, what's new…"
                          class="w-full px-3 py-2 rounded-lg border border-slate-200 text-sm focus:outline-none focus:ring-2 focus:ring-teal-500 resize-none"><?= e($info['notes']) ?></textarea>
            </div>

            <button type="submit"
                    class="w-full inline-flex items-center justify-center gap-2 h-10 rounded-lg text-sm font-semibold text-white bg-teal-600 hover:bg-teal-700 transition-colors">
                <?= icon('upload', 'w-4 h-4') ?>
                <?= $has ? 'Replace APK' : 'Upload APK' ?>
            </button>
        </form>

        <!-- Delete -->
        <?php if ($has): ?>
        <form method="post" data-confirm="Delete the <?= e($label) ?> APK? The download link will stop working immediately.">
            <?= csrf_field() ?>
            <input type="hidden" name="delete_app" value="<?= $app ?>">
            <button type="submit"
                    class="w-full inline-flex items-center justify-center gap-1.5 h-9 rounded-lg border border-red-200 text-red-600 text-xs font-semibold hover:bg-red-50 transition-colors">
                <?= icon('trash', 'w-3.5 h-3.5') ?> Remove APK
            </button>
        </form>
        <?php endif; ?>

    </div>
</section>
<?php endforeach; ?>
</div>

<?php admin_footer(); ?>
