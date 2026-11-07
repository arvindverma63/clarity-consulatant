<?php
/**
 * Messages in a conversation (oldest first). Also marks the conversation read for the caller.
 * Endpoint: GET /api/chat/messages.php?conversation_id=1[&after_id=120][&before_id=80][&limit=50]
 *   after_id  -> only newer messages (used for polling)
 *   before_id -> older page (used when scrolling up)
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/chat_helper.php';

ResponseHelper::initCors();
if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    ResponseHelper::error("Method Not Allowed. Use GET.", 405);
}

$auth = AuthHelper::requireAuth();
$userId = intval($auth['sub']);

$conversationId = intval($_GET['conversation_id'] ?? 0);
$afterId = intval($_GET['after_id'] ?? 0);
$beforeId = intval($_GET['before_id'] ?? 0);
$limit = max(1, min(100, intval($_GET['limit'] ?? 50)));

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    ChatHelper::ensureSchema($conn, $db->getDriver());
    $conv = ChatHelper::requireMembership($conn, $conversationId, $userId);

    if ($afterId > 0) {
        $stmt = $conn->prepare("SELECT * FROM chat_messages WHERE conversation_id = :c AND id > :a ORDER BY id ASC LIMIT $limit");
        $stmt->execute([':c' => $conversationId, ':a' => $afterId]);
        $rows = $stmt->fetchAll();
    } else {
        $sql = "SELECT * FROM chat_messages WHERE conversation_id = :c" . ($beforeId > 0 ? " AND id < :b" : "") . " ORDER BY id DESC LIMIT $limit";
        $stmt = $conn->prepare($sql);
        $params = [':c' => $conversationId];
        if ($beforeId > 0) $params[':b'] = $beforeId;
        $stmt->execute($params);
        $rows = array_reverse($stmt->fetchAll());
    }

    // Mark read for this user.
    $col = intval($conv['client_id']) === $userId ? 'client_unread' : 'consultant_unread';
    if (intval($conv[$col]) > 0) {
        $conn->prepare("UPDATE chat_conversations SET $col = 0 WHERE id = :id")->execute([':id' => $conversationId]);
    }

    // The other side has read everything up to this id (for "Seen" ticks).
    $peerCol = $col === 'client_unread' ? 'consultant_unread' : 'client_unread';

    ResponseHelper::success("Messages", [
        'messages'    => array_map(['ChatHelper', 'messageToApi'], $rows),
        'has_more'    => $afterId === 0 && count($rows) === $limit,
        'peer_unread' => intval($conv[$peerCol]),
    ]);
} catch (PDOException $e) {
    ResponseHelper::error("Could not load messages: " . $e->getMessage(), 500);
}
