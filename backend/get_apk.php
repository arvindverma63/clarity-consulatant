<?php
/**
 * APK download proxy.
 * Streams the APK through PHP so the host's static-file restrictions don't block it.
 * Usage: /backend/get_apk.php?app=client  or  ?app=consultant
 */
require_once __DIR__ . '/helpers/settings.php';

$app = in_array($_GET['app'] ?? '', ['client', 'consultant'], true) ? $_GET['app'] : null;
if (!$app) { http_response_code(400); exit('Invalid app.'); }

$filename = AppSettings::get("apk_{$app}_filename", '');
if (!$filename) { http_response_code(404); exit('No APK uploaded yet.'); }

$path = __DIR__ . '/uploads/apk/' . $filename;
if (!file_exists($path) || !is_readable($path)) {
    http_response_code(404);
    exit('APK file not found on server.');
}

$size = filesize($path);
header('Content-Type: application/vnd.android.package-archive');
header('Content-Disposition: attachment; filename="' . basename($filename) . '"');
header('Content-Length: ' . $size);
header('Cache-Control: no-store, no-cache, must-revalidate');
header('Pragma: no-cache');
header('X-Content-Type-Options: nosniff');

// Stream in 1 MB chunks to avoid memory exhaustion on large APKs
$fp = fopen($path, 'rb');
while (!feof($fp)) {
    echo fread($fp, 1048576);
    flush();
}
fclose($fp);
exit;
