<?php
/**
 * Avatar Upload API
 * Endpoint: POST /api/upload/avatar.php
 * Accepts either:
 *  1. Multipart form file ('avatar' or 'image')
 *  2. JSON body with base64 string: { "image_base64": "data:image/jpeg;base64,..." }
 */

require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$uploadsDir = __DIR__ . '/../../uploads/avatars';
if (!is_dir($uploadsDir)) {
    @mkdir($uploadsDir, 0777, true);
}

// Determine protocol and host
$protocol = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') ? "https://" : "http://";
$host = $_SERVER['HTTP_HOST'] ?? 'localhost';
$baseUrl = $protocol . $host;

// If inside /backend subfolder, compute relative public path
$scriptName = $_SERVER['SCRIPT_NAME'] ?? '';
$backendPath = '';
if (strpos($scriptName, '/backend/') !== false) {
    $backendPath = '/backend';
}

$filename = 'avatar_' . time() . '_' . bin2hex(random_bytes(6)) . '.jpg';
$targetPath = $uploadsDir . '/' . $filename;

// 1. Check multipart file upload
if (isset($_FILES['avatar']) && $_FILES['avatar']['error'] === UPLOAD_ERR_OK) {
    $tmpName = $_FILES['avatar']['tmp_name'];
    $allowed = ['image/jpeg', 'image/png', 'image/webp', 'image/jpg'];
    $finfo = finfo_open(FILEINFO_MIME_TYPE);
    $mime = finfo_file($finfo, $tmpName);
    finfo_close($finfo);

    if (!in_array($mime, $allowed)) {
        ResponseHelper::error("Invalid image format. Allowed: JPG, PNG, WEBP.", 422);
    }

    if (!move_uploaded_file($tmpName, $targetPath)) {
        ResponseHelper::error("Failed to save uploaded file.", 500);
    }

    $publicUrl = $baseUrl . $backendPath . '/uploads/avatars/' . $filename;
    ResponseHelper::success("Avatar uploaded successfully", ['url' => $publicUrl]);
}

// 2. Check JSON base64 upload
$input = ResponseHelper::getJsonInput();
$base64Data = $input['image_base64'] ?? ($input['avatar_base64'] ?? '');

if (!empty($base64Data)) {
    // Strip header if present (e.g. data:image/jpeg;base64,)
    if (preg_match('/^data:image\/(\w+);base64,/', $base64Data, $type)) {
        $base64Data = substr($base64Data, strpos($base64Data, ',') + 1);
    }

    $decoded = base64_decode($base64Data);
    if ($decoded === false) {
        ResponseHelper::error("Invalid base64 image data.", 422);
    }

    if (file_put_contents($targetPath, $decoded) === false) {
        ResponseHelper::error("Failed to write image file.", 500);
    }

    $publicUrl = $baseUrl . $backendPath . '/uploads/avatars/' . $filename;
    ResponseHelper::success("Avatar uploaded successfully", ['url' => $publicUrl]);
}

ResponseHelper::error("No image file or base64 data provided.", 422);
