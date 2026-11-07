<?php
/**
 * Delete a chat message.
 * Endpoint: POST /api/chat/delete.php
 * Body: { "message_id": 12, "scope": "me" | "everyone" }
 *   me       -> hidden only for the caller (any message)
 *   everyone -> sender only, within ChatHelper::DELETE_WINDOW; both sides see "This message was deleted"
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
$messageId = intval($input['message_id'] ?? 0);
$scope = $input['scope'] ?? '';

if (!in_array($scope, ['me', 'everyone'], true)) {
    ResponseHelper::error("scope must be 'me' or 'everyone'.", 422);
}

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    ChatHelper::ensureSchema($conn, $db->getDriver());

    $stmt = $conn->prepare("SELECT * FROM chat_messages WHERE id = :id LIMIT 1");
    $stmt->execute([':id' => $messageId]);
    $msg = $stmt->fetch();
    if (!$msg) {
        ResponseHelper::error("Message not found.", 404);
    }
    $conv = ChatHelper::requireMembership($conn, intval($msg['conversation_id']), $userId);

    if ($scope === 'me') {
        $col = ChatHelper::isClient($conv, $userId) ? 'hidden_client' : 'hidden_consultant';
        $conn->prepare("UPDATE chat_messages SET $col = 1 WHERE id = :id")->execute([':id' => $messageId]);
        ResponseHelper::success("Deleted for you", ['message_id' => $messageId, 'scope' => 'me']);
    }

    // Delete for everyone
    if (intval($msg['sender_id']) !== $userId) {
        ResponseHelper::error("You can only delete your own messages for everyone.", 403);
    }
    if (!empty($msg['deleted_at'])) {
        ResponseHelper::success("Already deleted", ['message_id' => $messageId, 'scope' => 'everyone']);
    }
    $age = time() - strtotime($msg['created_at'] . ' UTC');
    if ($age > ChatHelper::DELETE_WINDOW) {
        ResponseHelper::error("This message is too old to delete for everyone. You can still delete it for yourself.", 403);
    }

    $conn->prepare("UPDATE chat_messages SET deleted_at = :t, body = '', image_url = NULL, image_w = NULL, image_h = NULL WHERE id = :id")
         ->execute([':t' => ChatHelper::nowUtc(), ':id' => $messageId]);
    ChatHelper::refreshPreview($conn, intval($msg['conversation_id']));

    ResponseHelper::success("Deleted for everyone", ['message_id' => $messageId, 'scope' => 'everyone']);
} catch (PDOException $e) {
    ResponseHelper::error("Could not delete message: " . $e->getMessage(), 500);
}
