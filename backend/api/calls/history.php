<?php
/**
 * Call History API
 * Endpoint: GET /api/calls/history.php
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';

ResponseHelper::initCors();

$auth = AuthHelper::requireAuth();
$userId = intval($auth['sub']);

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database unavailable", 500);
}

try {
    $stmt = $conn->prepare("
        SELECT cs.id, cs.room_id, cs.call_type, cs.status, cs.start_time, cs.end_time, 
               cs.duration_seconds, cs.total_cost, cs.created_at,
               c.id as caller_id, c.name as caller_name, c.avatar as caller_avatar, c.title as caller_title,
               r.id as receiver_id, r.name as receiver_name, r.avatar as receiver_avatar, r.title as receiver_title
        FROM call_sessions cs
        JOIN users c ON cs.caller_id = c.id
        JOIN users r ON cs.receiver_id = r.id
        WHERE cs.caller_id = :user_id OR cs.receiver_id = :user_id2
        ORDER BY cs.created_at DESC
        LIMIT 50
    ");

    $stmt->execute([
        ':user_id'  => $userId,
        ':user_id2' => $userId
    ]);

    $calls = $stmt->fetchAll();

    foreach ($calls as &$call) {
        $call['id'] = intval($call['id']);
        $call['caller_id'] = intval($call['caller_id']);
        $call['receiver_id'] = intval($call['receiver_id']);
        $call['duration_seconds'] = intval($call['duration_seconds']);
        $call['total_cost'] = floatval($call['total_cost']);
        $call['is_caller'] = ($call['caller_id'] === $userId);
        $call['peer_name'] = $call['is_caller'] ? $call['receiver_name'] : $call['caller_name'];
        $call['peer_avatar'] = $call['is_caller'] ? $call['receiver_avatar'] : $call['caller_avatar'];
        $call['peer_title'] = $call['is_caller'] ? $call['receiver_title'] : $call['caller_title'];
    }

    ResponseHelper::success("Call history retrieved", ['calls' => $calls]);

} catch (PDOException $e) {
    ResponseHelper::error("Failed to fetch call history: " . $e->getMessage(), 500);
}
