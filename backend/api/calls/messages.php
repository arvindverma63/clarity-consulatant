<?php
/**
 * Get In-Call Security Messages & Transcript API
 * Endpoint: GET /api/calls/messages.php?room_id=room_xxx
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';

ResponseHelper::initCors();

$auth = AuthHelper::requireAuth();
$userId = intval($auth['sub']);

$roomId = trim($_GET['room_id'] ?? '');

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
        SELECT cm.id, cm.room_id, cm.sender_id, cm.sender_name, cm.sender_role, cm.message, cm.created_at,
               u.avatar as sender_avatar
        FROM call_messages cm
        LEFT JOIN users u ON cm.sender_id = u.id
        WHERE cm.room_id = :room_id
        ORDER BY cm.created_at ASC
    ");
    $stmt->execute([':room_id' => $roomId]);
    $messages = $stmt->fetchAll();

    foreach ($messages as &$m) {
        $m['id'] = intval($m['id']);
        $m['sender_id'] = intval($m['sender_id']);
    }

    ResponseHelper::success("Call messages retrieved", [
        'room_id'  => $roomId,
        'count'    => count($messages),
        'messages' => $messages,
    ]);

} catch (PDOException $e) {
    ResponseHelper::error("Failed to query call messages: " . $e->getMessage(), 500);
}
