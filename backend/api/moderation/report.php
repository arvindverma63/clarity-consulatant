<?php
/**
 * Submit Moderation & Violation Report API
 * Endpoint: POST /api/moderation/report.php
 * Accepts: { "room_id", "offender_id", "reason", "type", "screenshot_base64", "content_snippet" }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/moderation_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$auth = AuthHelper::requireAuth();
$reporterId = intval($auth['sub']);

$input = ResponseHelper::getJsonInput();
$offenderId = intval($input['offender_id'] ?? 0);
$roomId = trim($input['room_id'] ?? '');
$reason = trim($input['reason'] ?? 'Inappropriate / prohibited content');
$type = in_array($input['type'] ?? '', ['video_call', 'chat_image', 'chat_text']) ? $input['type'] : 'video_call';
$snippet = trim($input['content_snippet'] ?? '');
$screenshotBase64 = (string)($input['screenshot_base64'] ?? '');

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    ModerationHelper::ensureSchema($conn, $dbInstance->getDriver());

    // If offender_id is not passed, deduce from room_id
    if ($offenderId <= 0 && $roomId !== '') {
        $sessStmt = $conn->prepare("SELECT caller_id, receiver_id FROM call_sessions WHERE room_id = :r LIMIT 1");
        $sessStmt->execute([':r' => $roomId]);
        $sess = $sessStmt->fetch();
        if ($sess) {
            $offenderId = ($sess['caller_id'] == $reporterId) ? intval($sess['receiver_id']) : intval($sess['caller_id']);
        }
    }

    if ($offenderId <= 0) {
        ResponseHelper::error("Could not identify the offending participant.", 422);
    }

    // Save screenshot evidence if provided
    $screenshotUrl = null;
    if ($screenshotBase64 !== '') {
        $screenshotUrl = ModerationHelper::saveScreenshot($screenshotBase64, 'violation_' . $type);
    }

    $reportId = ModerationHelper::logReport($conn, [
        'reporter_id'     => $reporterId,
        'offender_id'     => $offenderId,
        'type'            => $type,
        'reason'          => $reason,
        'content_snippet' => $snippet,
        'screenshot_url'  => $screenshotUrl,
        'room_id'         => $roomId !== '' ? $roomId : null,
    ]);

    ResponseHelper::success("Report submitted successfully. Incident screenshot and details forwarded to the administration team.", [
        'report_id'       => $reportId,
        'screenshot_url'  => $screenshotUrl,
        'status'          => 'pending',
    ], 201);

} catch (PDOException $e) {
    ResponseHelper::error("Failed to record moderation report: " . $e->getMessage(), 500);
}

