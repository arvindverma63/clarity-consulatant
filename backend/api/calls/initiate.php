<?php
/**
 * Initiate Video/Audio Call API
 * Endpoint: POST /api/calls/initiate.php
 * Payload: { "receiver_id": 2, "call_type": "video" }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/chat_helper.php';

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
    $recStmt = $conn->prepare("SELECT id, name, avatar, role, is_online, device_token FROM users WHERE id = :id LIMIT 1");
    $recStmt->execute([':id' => $receiverId]);
    $receiver = $recStmt->fetch();

    if (!$receiver) {
        ResponseHelper::error("Receiver not found", 404);
    }

    // Blocked in chat (either side) -> no calls either.
    if (ChatHelper::isBlockedBetween($conn, $callerId, $receiverId)) {
        ResponseHelper::error("This call can't be placed.", 403);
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

    // Trigger FCM background push if receiver has a registered device_token
    if (!empty($receiver['device_token'])) {
        $callerStmt = $conn->prepare("SELECT name, avatar, title FROM users WHERE id = :id LIMIT 1");
        $callerStmt->execute([':id' => $callerId]);
        $callerUser = $callerStmt->fetch();
        $callerName = $callerUser ? $callerUser['name'] : 'Ank Talks User';
        $callerAvatar = $callerUser ? ($callerUser['avatar'] ?? '') : '';
        $callerTitle = $callerUser ? ($callerUser['title'] ?? '') : '';

        $fcmPayload = [
            'to' => $receiver['device_token'],
            'priority' => 'high',
            'content_available' => true,
            'notification' => [
                'title' => '📞 Incoming ' . ucfirst($callType) . ' Call',
                'body' => $callerName . ' is calling you on Ank Talks...',
                'sound' => 'whatsapp_ringtone',
                'android_channel_id' => 'clarity_incoming_calls',
                'click_action' => 'FLUTTER_NOTIFICATION_CLICK'
            ],
            'data' => [
                'type' => 'incoming_call',
                'room_id' => $roomId,
                'caller_id' => strval($callerId),
                'caller_name' => $callerName,
                'caller_avatar' => $callerAvatar,
                'caller_title' => $callerTitle,
                'call_type' => $callType,
                'click_action' => 'FLUTTER_NOTIFICATION_CLICK'
            ]
        ];

        $ch = curl_init('https://fcm.googleapis.com/fcm/send');
        curl_setopt($ch, CURLOPT_POST, true);
        curl_setopt($ch, CURLOPT_HTTPHEADER, [
            'Authorization: key=AIzaSyC7SJXT92-2JCE_l7rESoXXFufV_zBnqnA',
            'Content-Type: application/json'
        ]);
        curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
        curl_setopt($ch, CURLOPT_SSL_VERIFYPEER, false);
        curl_setopt($ch, CURLOPT_TIMEOUT, 3);
        curl_setopt($ch, CURLOPT_POSTFIELDS, json_encode($fcmPayload));
        curl_exec($ch);
        curl_close($ch);
    }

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
