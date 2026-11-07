<?php
/**
 * List the signed-in user's conversations, newest activity first.
 * Endpoint: GET /api/chat/conversations.php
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

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    ChatHelper::ensureSchema($conn, $db->getDriver());

    $stmt = $conn->prepare(ChatHelper::conversationSelect() . "
        WHERE c.client_id = :u1 OR c.consultant_id = :u2
        ORDER BY CASE WHEN c.last_message_at IS NULL THEN 1 ELSE 0 END, c.last_message_at DESC, c.id DESC
        LIMIT 200");
    $stmt->execute([':me' => $userId, ':u1' => $userId, ':u2' => $userId]);

    $list = [];
    $unread = 0;
    foreach ($stmt->fetchAll() as $row) {
        $item = ChatHelper::conversationToApi($row, $userId);
        $unread += $item['unread'];
        $list[] = $item;
    }

    ResponseHelper::success("Conversations", ['conversations' => $list, 'total_unread' => $unread]);
} catch (PDOException $e) {
    ResponseHelper::error("Could not load conversations: " . $e->getMessage(), 500);
}
