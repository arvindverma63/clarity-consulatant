<?php
/**
 * Respond to Call (Accept / Reject) API
 * Endpoint: POST /api/calls/respond.php
 * Payload: { "room_id": "room_xxx", "action": "accept" | "reject" }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$auth = AuthHelper::requireAuth();
$userId = intval($auth['sub']);

$input = ResponseHelper::getJsonInput();
$roomId = trim($input['room_id'] ?? '');
$action = strtolower(trim($input['action'] ?? ''));

if (empty($roomId) || !in_array($action, ['accept', 'reject'])) {
    ResponseHelper::error("room_id and valid action ('accept' or 'reject') are required.", 422);
}

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database unavailable", 500);
}

try {
    $stmt = $conn->prepare("SELECT * FROM call_sessions WHERE room_id = :room_id LIMIT 1");
    $stmt->execute([':room_id' => $roomId]);
    $call = $stmt->fetch();

    if (!$call) {
        ResponseHelper::error("Call session not found.", 404);
    }

    if (intval($call['receiver_id']) !== $userId && intval($call['caller_id']) !== $userId) {
        ResponseHelper::error("Unauthorized to respond to this call.", 403);
    }

    if ($action === 'accept') {
        $updateStmt = $conn->prepare("
            UPDATE call_sessions 
            SET status = 'accepted', start_time = NOW()
            WHERE room_id = :room_id
        ");
        $newStatus = 'accepted';
    } else {
        $updateStmt = $conn->prepare("
            UPDATE call_sessions 
            SET status = 'rejected', end_time = NOW()
            WHERE room_id = :room_id
        ");
        $newStatus = 'rejected';
    }

    $updateStmt->execute([':room_id' => $roomId]);

    ResponseHelper::success("Call status updated to $newStatus", [
        'room_id' => $roomId,
        'status'  => $newStatus
    ]);

} catch (PDOException $e) {
    ResponseHelper::error("Failed to update call status: " . $e->getMessage(), 500);
}
