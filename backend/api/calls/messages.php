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
    // 1. Fetch Session Info
    $sessionStmt = $conn->prepare("
        SELECT cs.id, cs.room_id, cs.caller_id, cs.receiver_id, cs.call_type, cs.status, cs.duration_seconds, cs.total_cost,
               c.name as caller_name, c.avatar as caller_avatar,
               r.name as receiver_name, r.avatar as receiver_avatar
        FROM call_sessions cs
        LEFT JOIN users c ON cs.caller_id = c.id
        LEFT JOIN users r ON cs.receiver_id = r.id
        WHERE cs.room_id = :room_id
        LIMIT 1
    ");
    $sessionStmt->execute([':room_id' => $roomId]);
    $session = $sessionStmt->fetch();

    // 2. Fetch Messages
    $stmt = $conn->prepare("
        SELECT cm.id, cm.room_id, cm.sender_id, cm.sender_name, cm.sender_role, cm.message, cm.created_at,
               COALESCE(cm.call_type, 'audio') as call_type,
               u.avatar as sender_avatar
        FROM call_messages cm
        LEFT JOIN users u ON cm.sender_id = u.id
        WHERE cm.room_id = :room_id
        ORDER BY cm.created_at ASC, cm.id ASC
    ");
    $stmt->execute([':room_id' => $roomId]);
    $messages = $stmt->fetchAll();

    foreach ($messages as &$m) {
        $m['id'] = intval($m['id']);
        $m['sender_id'] = intval($m['sender_id']);
    }

    ResponseHelper::success("Call messages retrieved", [
        'room_id'   => $roomId,
        'call_type' => $session ? $session['call_type'] : ($messages[0]['call_type'] ?? 'audio'),
        'session'   => $session,
        'count'     => count($messages),
        'messages'  => $messages,
    ]);

} catch (PDOException $e) {
    ResponseHelper::error("Failed to query call messages: " . $e->getMessage(), 500);
}
