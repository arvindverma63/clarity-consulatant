<?php
// Kill any output buffering so headers can be sent cleanly
while (ob_get_level()) ob_end_clean();

// No time limit — large APK files can take a while to stream
set_time_limit(0);
ignore_user_abort(true);

// Suppress HTML error output — errors go to log, not to the response
ini_set('display_errors', '0');
error_reporting(E_ALL);

require_once __DIR__ . '/helpers/settings.php';

$app = $_GET['app'] ?? '';
if (!in_array($app, ['client', 'consultant'], true)) {
    http_response_code(400);
    header('Content-Type: text/plain');
    exit('Invalid app parameter.');
}

$filename = AppSettings::get("apk_{$app}_filename", '');
if ($filename === '') {
    http_response_code(404);
    header('Content-Type: text/plain');
    exit('No APK has been uploaded for this app yet.');
}

// Resolve path — this file lives at backend/get_apk.php
// Admin uploads to backend/uploads/apk/ (from __DIR__.'/../uploads/apk/' in admin/apk.php)
$path = __DIR__ . '/uploads/apk/' . basename($filename);

if (!file_exists($path)) {
    http_response_code(404);
    header('Content-Type: text/plain');
    error_log("APK not found: $path (app=$app filename=$filename)");
    exit('APK file not found on server. Please re-upload via the admin panel.');
}

$size = filesize($path);

// Send all headers before any output
header('Content-Type: application/vnd.android.package-archive');
header('Content-Disposition: attachment; filename="' . basename($filename) . '"');
header('Content-Length: ' . $size);
header('Cache-Control: no-store');
header('Pragma: no-cache');
header('X-Content-Type-Options: nosniff');

// Use PHP's built-in readfile — most efficient and memory-safe
readfile($path);
exit;
