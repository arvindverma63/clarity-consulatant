<?php
/**
 * Initiate Video/Audio Call API
 * Endpoint: POST /api/calls/initiate.php
 * Payload: { "receiver_id": 2, "call_type": "video" }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$auth = AuthHelper::requireAuth();
$callerId = intval($auth['sub']);

$input = ResponseHelper::getJsonInput();
$receiverId = intval($input['receiver_id'] ?? 0);
$callType   = in_array($input['call_type'] ?? '', ['video', 'audio']) ? $input['call_type'] : 'video';

if ($receiverId <= 0) {
    ResponseHelper::error("Receiver ID is required.", 422);
}

if ($callerId === $receiverId) {
    ResponseHelper::error("You cannot initiate a call with yourself.", 422);
}

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database unavailable", 500);
}

try {
    // Check receiver exists
    $recStmt = $conn->prepare("SELECT id, name, avatar, role, is_online FROM users WHERE id = :id LIMIT 1");
    $recStmt->execute([':id' => $receiverId]);
    $receiver = $recStmt->fetch();

    if (!$receiver) {
        ResponseHelper::error("Receiver not found", 404);
    }

    // Generate unique Room ID
    $roomId = 'room_' . time() . '_' . substr(bin2hex(random_bytes(6)), 0, 8);

    // Insert call session
    $stmt = $conn->prepare("
        INSERT INTO call_sessions (room_id, caller_id, receiver_id, call_type, status)
        VALUES (:room_id, :caller_id, :receiver_id, :call_type, 'ringing')
    ");

    $stmt->execute([
        ':room_id'     => $roomId,
        ':caller_id'   => $callerId,
        ':receiver_id' => $receiverId,
        ':call_type'   => $callType
    ]);

    $sessionId = $conn->lastInsertId();

    ResponseHelper::success("Call initiated successfully", [
        'session_id'  => intval($sessionId),
        'room_id'     => $roomId,
        'caller_id'   => $callerId,
        'receiver_id' => $receiverId,
        'call_type'   => $callType,
        'status'      => 'ringing',
        'receiver'    => [
            'id'     => intval($receiver['id']),
            'name'   => $receiver['name'],
            'avatar' => $receiver['avatar']
        ]
    ], 201);

} catch (PDOException $e) {
    ResponseHelper::error("Failed to initiate call: " . $e->getMessage(), 500);
}
