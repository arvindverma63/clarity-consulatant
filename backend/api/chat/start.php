<?php
/**
 * Open (or create) the conversation between the signed-in user and another user.
 * Endpoint: POST /api/chat/start.php
 * Body: { "peer_id": 5 }
 * One side must be a client and the other a consultant.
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
$userId = intval($auth['sub']);
$peerId = intval(ResponseHelper::getJsonInput()['peer_id'] ?? 0);

if ($peerId <= 0 || $peerId === $userId) {
    ResponseHelper::error("Choose someone to message.", 422);
}

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    ChatHelper::ensureSchema($conn, $db->getDriver());

    $roles = $conn->prepare("SELECT id, role FROM users WHERE id IN (:a, :b)");
    $roles->execute([':a' => $userId, ':b' => $peerId]);
    $byId = [];
    foreach ($roles->fetchAll() as $r) {
        $byId[intval($r['id'])] = $r['role'];
    }
    if (!isset($byId[$userId], $byId[$peerId])) {
        ResponseHelper::error("User not found.", 404);
    }

    if ($byId[$userId] === 'client' && $byId[$peerId] === 'consultant') {
        $clientId = $userId;
        $consultantId = $peerId;
    } elseif ($byId[$userId] === 'consultant' && $byId[$peerId] === 'client') {
        $clientId = $peerId;
        $consultantId = $userId;
    } else {
        ResponseHelper::error("Chat is only available between clients and consultants.", 403);
    }

    $find = $conn->prepare("SELECT id FROM chat_conversations WHERE client_id = :c AND consultant_id = :k LIMIT 1");
    $find->execute([':c' => $clientId, ':k' => $consultantId]);
    $id = $find->fetchColumn();

    if (!$id) {
        try {
            $conn->prepare("INSERT INTO chat_conversations (client_id, consultant_id, created_at, request_status) VALUES (:c, :k, :t, 'none')")
                 ->execute([':c' => $clientId, ':k' => $consultantId, ':t' => ChatHelper::nowUtc()]);
            $id = $conn->lastInsertId();
        } catch (PDOException $e) {
            // Created concurrently by the other side; read it back.
            $find->execute([':c' => $clientId, ':k' => $consultantId]);
            $id = $find->fetchColumn();
        }
    }

    $stmt = $conn->prepare(ChatHelper::conversationSelect() . " WHERE c.id = :id");
    $stmt->execute([':me' => $userId, ':id' => $id]);
    ResponseHelper::success("Conversation ready", ['conversation' => ChatHelper::conversationToApi($stmt->fetch(), $userId)]);
} catch (PDOException $e) {
    ResponseHelper::error("Could not open conversation: " . $e->getMessage(), 500);
}
