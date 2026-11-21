<?php
/**
 * Upload Call Screenshot
 * POST /api/calls/screenshot.php
 * Auth: Bearer token
 * Body: { "room_id": "room_xxx", "image_data": "<base64 PNG/JPEG>" }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed", 405);
}

$auth = AuthHelper::requireAuth();
$userId = intval($auth['sub']);

$input = ResponseHelper::getJsonInput();
$roomId    = trim($input['room_id'] ?? '');
$imageData = trim($input['image_data'] ?? '');

if (empty($roomId) || empty($imageData)) {
    ResponseHelper::error("room_id and image_data are required.", 422);
}

$imgBytes = base64_decode($imageData, true);
if ($imgBytes === false || strlen($imgBytes) < 100) {
    ResponseHelper::error("Invalid image_data.", 422);
}

// Save file
$dir = __DIR__ . '/../../../uploads/call_screenshots/' . preg_replace('/[^a-zA-Z0-9_\-]/', '_', $roomId);
if (!is_dir($dir)) {
    mkdir($dir, 0755, true);
}
$filename = gmdate('Ymd_His') . '_' . $userId . '.jpg';
$filepath = $dir . '/' . $filename;

if (file_put_contents($filepath, $imgBytes) === false) {
    ResponseHelper::error("Failed to save screenshot.", 500);
}

// Record in DB
$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if ($conn) {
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
        $stmt = $conn->prepare("INSERT INTO call_screenshots (room_id, user_id, file_path) VALUES (:room, :uid, :path)");
        $stmt->execute([':room' => $roomId, ':uid' => $userId, ':path' => 'uploads/call_screenshots/' . basename($dir) . '/' . $filename]);
    } catch (Throwable $e) {
        // non-fatal — file is already saved
    }
}

ResponseHelper::success("Screenshot saved.", ['filename' => $filename]);
