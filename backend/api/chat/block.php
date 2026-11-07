<?php
/**
 * Block or unblock the other person in a conversation.
 * Endpoint: POST /api/chat/block.php
 * Body: { "conversation_id": 1, "blocked": true }
 * A block stops messages and calls in both directions. The blocked person is not told.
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
$input = ResponseHelper::getJsonInput();
$conversationId = intval($input['conversation_id'] ?? 0);
$blocked = filter_var($input['blocked'] ?? false, FILTER_VALIDATE_BOOLEAN);

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    ChatHelper::ensureSchema($conn, $db->getDriver());
    $conv = ChatHelper::requireMembership($conn, $conversationId, $userId);
    $col = ChatHelper::isClient($conv, $userId) ? 'client_blocked' : 'consultant_blocked';
    $conn->prepare("UPDATE chat_conversations SET $col = :b WHERE id = :id")->execute([':b' => $blocked ? 1 : 0, ':id' => $conversationId]);
    ResponseHelper::success($blocked ? "Blocked" : "Unblocked", ['conversation_id' => $conversationId, 'blocked_by_me' => $blocked]);
} catch (PDOException $e) {
    ResponseHelper::error("Could not update block: " . $e->getMessage(), 500);
}
