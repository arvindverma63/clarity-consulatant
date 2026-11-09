<?php
/**
 * Push Incoming Call Notification via FCM
 * Endpoint: POST /api/calls/notify.php
 * Payload: { "receiver_id": 2, "room_id": "room_xxx", "call_type": "video" }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/push_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$auth = AuthHelper::requireAuth();
$callerId = intval($auth['sub']);

$input = ResponseHelper::getJsonInput();
$receiverId = intval($input['receiver_id'] ?? 0);
$roomId     = trim($input['room_id'] ?? '');
$callType   = trim($input['call_type'] ?? 'video');

if ($receiverId <= 0 || empty($roomId)) {
    ResponseHelper::error("receiver_id and room_id are required.", 422);
}

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database unavailable", 500);
}

try {
    // 1. Get caller details
    $callerStmt = $conn->prepare("SELECT id, name, avatar, title FROM users WHERE id = :id LIMIT 1");
    $callerStmt->execute([':id' => $callerId]);
    $caller = $callerStmt->fetch();

    $callerName = $caller ? $caller['name'] : 'Ank Talks User';
    $callerAvatar = $caller ? ($caller['avatar'] ?? '') : '';
    $callerTitle = $caller ? ($caller['title'] ?? '') : '';

    // 2. Get receiver device_token
    $recStmt = $conn->prepare("SELECT id, name, device_token FROM users WHERE id = :id LIMIT 1");
    $recStmt->execute([':id' => $receiverId]);
    $receiver = $recStmt->fetch();

    if (!$receiver || empty($receiver['device_token'])) {
        ResponseHelper::success("Receiver has no registered FCM device token yet.", [
            'sent' => false,
            'reason' => 'no_device_token'
        ]);
        exit;
    }

    // 3. Send FCM push (HTTP v1; the legacy /fcm/send API was shut down by Google).
    // $dataOnly = true: no notification block so Android triggers our background handler
    // even when the app is killed, allowing the custom heads-up with Accept/Decline to show.
    $push = PushHelper::send(
        $receiver['device_token'],
        'Incoming ' . $callType . ' call',
        $callerName . ' is calling you on Ank Talks',
        [
            'type'          => 'incoming_call',
            'room_id'       => $roomId,
            'caller_id'     => strval($callerId),
            'caller_name'   => $callerName,
            'caller_avatar' => $callerAvatar,
            'caller_title'  => $callerTitle,
            'call_type'     => $callType,
        ],
        'clarity_incoming_calls',
        'whatsapp_ringtone',
        true
    );

    ResponseHelper::success($push['sent'] ? "Call notification dispatched" : "Call notification not sent", $push);

} catch (Exception $e) {
    ResponseHelper::error("Notification failed: " . $e->getMessage(), 500);
}
