<?php
/**
 * End Call API
 * Endpoint: POST /api/calls/end.php
 * Payload: { "room_id": "room_xxx" }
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

if (empty($roomId)) {
    ResponseHelper::error("room_id is required.", 422);
}

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database unavailable", 500);
}

try {
    $stmt = $conn->prepare("
        SELECT cs.*, u.hourly_rate
        FROM call_sessions cs
        JOIN users u ON cs.receiver_id = u.id
        WHERE cs.room_id = :room_id
        LIMIT 1
    ");
    $stmt->execute([':room_id' => $roomId]);
    $call = $stmt->fetch();

    if (!$call) {
        ResponseHelper::error("Call not found.", 404);
    }

    $startTime = !empty($call['start_time']) ? strtotime($call['start_time']) : time();
    $endTime = time();
    $duration = max(0, $endTime - $startTime);
    $hourlyRate = floatval($call['hourly_rate']);
    $totalCost = round(($duration / 3600) * $hourlyRate, 2);

    $updateStmt = $conn->prepare("
        UPDATE call_sessions
        SET status = 'ended',
            end_time = NOW(),
            duration_seconds = :duration,
            total_cost = :total_cost
        WHERE room_id = :room_id
    ");

    $updateStmt->execute([
        ':duration'   => $duration,
        ':total_cost' => $totalCost,
        ':room_id'    => $roomId
    ]);

    ResponseHelper::success("Call ended successfully", [
        'room_id'          => $roomId,
        'duration_seconds' => $duration,
        'total_cost'       => $totalCost,
        'status'           => 'ended'
    ]);

} catch (PDOException $e) {
    ResponseHelper::error("Failed to end call: " . $e->getMessage(), 500);
}
