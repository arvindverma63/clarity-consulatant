<?php
/**
 * Push Incoming Call Notification via FCM
 * Endpoint: POST /api/calls/notify.php
 * Payload: { "receiver_id": 2, "room_id": "room_xxx", "call_type": "video" }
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

    $callerName = $caller ? $caller['name'] : 'Clarity User';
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

    $deviceToken = $receiver['device_token'];

    // 3. Send FCM High-Priority Push Notification
    $fcmServerKey = 'AIzaSyC7SJXT92-2JCE_l7rESoXXFufV_zBnqnA'; // Project API Key / Server Key
    $fcmUrl = 'https://fcm.googleapis.com/fcm/send';

    $payload = [
        'to' => $deviceToken,
        'priority' => 'high',
        'content_available' => true,
        'notification' => [
            'title' => '📞 Incoming ' . ucfirst($callType) . ' Call',
            'body' => $callerName . ' is calling you on Clarity...',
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

    $headers = [
        'Authorization: key=' . $fcmServerKey,
        'Content-Type: application/json'
    ];

    $ch = curl_init();
    curl_setopt($ch, CURLOPT_URL, $fcmUrl);
    curl_setopt($ch, CURLOPT_POST, true);
    curl_setopt($ch, CURLOPT_HTTPHEADER, $headers);
    curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
    curl_setopt($ch, CURLOPT_SSL_VERIFYPEER, false);
    curl_setopt($ch, CURLOPT_POSTFIELDS, json_encode($payload));
    $result = curl_exec($ch);
    $httpCode = curl_getinfo($ch, CURLINFO_HTTP_CODE);
    curl_close($ch);

    ResponseHelper::success("Call notification dispatched", [
        'sent' => true,
        'http_code' => $httpCode,
        'fcm_response' => json_decode($result, true)
    ]);

} catch (Exception $e) {
    ResponseHelper::error("Notification failed: " . $e->getMessage(), 500);
}
