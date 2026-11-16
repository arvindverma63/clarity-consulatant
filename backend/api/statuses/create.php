<?php
/**
 * Create a Status Update (WhatsApp-style 24-hour expiring status)
 * Endpoint: POST /api/statuses/create.php
 * Only consultants can post status updates.
 * 
 * Body:
 * {
 *   "image_base64": "<optional base64 image data>",
 *   "caption": "Optional caption or status text",
 *   "bg_color": "#075E54",
 *   "font_style": "default"
 * }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/status_helper.php';
require_once __DIR__ . '/../../helpers/image_host.php';

ResponseHelper::initCors();
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$auth = AuthHelper::requireAuth();
$userId = (int)$auth['sub'];

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    StatusHelper::ensureSchema($conn, $db->getDriver());

    $user = StatusHelper::getUser($conn, $userId);
    if (!$user) {
        ResponseHelper::error("User account not found.", 404);
    }

    if ($user['role'] !== 'consultant') {
        ResponseHelper::error("Only consultants can upload status updates.", 403);
    }

    $input = ResponseHelper::getJsonInput();
    $imageBase64 = trim((string)($input['image_base64'] ?? ''));
    $caption = trim((string)($input['caption'] ?? ''));
    $bgColor = trim((string)($input['bg_color'] ?? '#075E54'));
    $fontStyle = trim((string)($input['font_style'] ?? 'default'));

    if (empty($imageBase64) && empty($caption)) {
        ResponseHelper::error("Please provide a photo or text for your status.", 422);
    }

    $mediaType = 'text';
    $mediaUrl = null;

    if (!empty($imageBase64)) {
        $uploadResult = ImageHost::uploadBase64($imageBase64);
        $mediaUrl = $uploadResult['url'] ?? null;
        $mediaType = 'image';
    }

    $now = StatusHelper::nowUtc();
    // Expires in exactly 24 hours (86400 seconds)
    $expiresAt = gmdate('Y-m-d H:i:s', time() + 86400);

    $stmt = $conn->prepare("
        INSERT INTO statuses (consultant_id, media_type, media_url, caption, bg_color, font_style, views_count, created_at, expires_at)
        VALUES (:cid, :mtype, :murl, :cap, :bg, :font, 0, :cat, :eat)
    ");
    $stmt->execute([
        ':cid' => $userId,
        ':mtype' => $mediaType,
        ':murl' => $mediaUrl,
        ':cap' => $caption,
        ':bg' => !empty($bgColor) ? $bgColor : '#075E54',
        ':font' => !empty($fontStyle) ? $fontStyle : 'default',
        ':cat' => $now,
        ':eat' => $expiresAt,
    ]);

    $statusId = (int)$conn->lastInsertId();

    $stmtGet = $conn->prepare("SELECT * FROM statuses WHERE id = :id LIMIT 1");
    $stmtGet->execute([':id' => $statusId]);
    $createdRow = $stmtGet->fetch(PDO::FETCH_ASSOC);

    ResponseHelper::success("Status uploaded successfully. It will automatically expire in 24 hours.", [
        'status' => StatusHelper::formatStatusItem($createdRow, $userId),
    ], 201);
} catch (Exception $e) {
    ResponseHelper::error("Could not upload status: " . $e->getMessage(), 500);
}

