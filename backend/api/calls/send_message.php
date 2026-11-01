<?php
/**
 * In-Call Security Text / Chat Message API
 * Endpoint: POST /api/calls/send_message.php
 * Payload: { "room_id": "room_xxx", "message": "Security transcript or chat text" }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$auth = AuthHelper::requireAuth();
$senderId = intval($auth['sub']);

$input = ResponseHelper::getJsonInput();
$roomId  = trim($input['room_id'] ?? '');
$message = trim($input['message'] ?? '');

if (empty($roomId) || empty($message)) {
    ResponseHelper::error("room_id and message are required.", 422);
}

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database unavailable", 500);
}

try {
    // 1. Fetch sender name and role
    $userStmt = $conn->prepare("SELECT name, role FROM users WHERE id = :id LIMIT 1");
    $userStmt->execute([':id' => $senderId]);
    $user = $userStmt->fetch();

    $senderName = $user ? $user['name'] : 'User #' . $senderId;
    $senderRole = $user ? $user['role'] : 'client';

    // 2. Insert into call_messages table for permanent security audit
    $insert = $conn->prepare("
        INSERT INTO call_messages (room_id, sender_id, sender_name, sender_role, message)
        VALUES (:room_id, :sender_id, :sender_name, :sender_role, :message)
    ");
    $insert->execute([
        ':room_id'     => $roomId,
        ':sender_id'   => $senderId,
        ':sender_name' => $senderName,
        ':sender_role' => $senderRole,
        ':message'     => $message,
    ]);

    $messageId = $conn->lastInsertId();

    ResponseHelper::success("Message saved for security audit", [
        'id'          => intval($messageId),
        'room_id'     => $roomId,
        'sender_id'   => $senderId,
        'sender_name' => $senderName,
        'sender_role' => $senderRole,
        'message'     => $message,
        'created_at'  => date('Y-m-d H:i:s'),
    ], 201);

} catch (PDOException $e) {
    ResponseHelper::error("Failed to archive message: " . $e->getMessage(), 500);
}
