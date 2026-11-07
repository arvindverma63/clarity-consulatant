<?php
/**
 * Send a chat message. Saved in our database; the recipient gets an FCM push (if configured).
 * Endpoint: POST /api/chat/send.php
 * Body: { "conversation_id": 1, "body": "Hello" }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/chat_helper.php';
require_once __DIR__ . '/../../helpers/push_helper.php';

ResponseHelper::initCors();
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$auth = AuthHelper::requireAuth();
$userId = intval($auth['sub']);

$input = ResponseHelper::getJsonInput();
$conversationId = intval($input['conversation_id'] ?? 0);
$body = trim((string)($input['body'] ?? ''));

if ($body === '') {
    ResponseHelper::error("Message is empty.", 422);
}
if (mb_strlen($body) > ChatHelper::MAX_LENGTH) {
    ResponseHelper::error("Message is too long (max " . ChatHelper::MAX_LENGTH . " characters).", 422);
}

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    ChatHelper::ensureSchema($conn, $db->getDriver());
    $conv = ChatHelper::requireMembership($conn, $conversationId, $userId);

    $isClient = intval($conv['client_id']) === $userId;
    $peerId = intval($isClient ? $conv['consultant_id'] : $conv['client_id']);
    $peerUnreadCol = $isClient ? 'consultant_unread' : 'client_unread';
    $now = ChatHelper::nowUtc();

    $conn->beginTransaction();
    $conn->prepare("INSERT INTO chat_messages (conversation_id, sender_id, body, created_at) VALUES (:c, :s, :b, :t)")
         ->execute([':c' => $conversationId, ':s' => $userId, ':b' => $body, ':t' => $now]);
    $messageId = intval($conn->lastInsertId());
    $conn->prepare("
        UPDATE chat_conversations
        SET last_message = :b, last_sender_id = :s, last_message_at = :t, $peerUnreadCol = $peerUnreadCol + 1
        WHERE id = :c
    ")->execute([':b' => mb_substr($body, 0, 200), ':s' => $userId, ':t' => $now, ':c' => $conversationId]);
    $conn->commit();

    $message = ChatHelper::messageToApi([
        'id' => $messageId, 'conversation_id' => $conversationId, 'sender_id' => $userId,
        'body' => $body, 'created_at' => $now,
    ]);

    // Push to the other person (best effort; message is already saved).
    $push = ['sent' => false, 'reason' => 'no_device_token'];
    $users = $conn->prepare("SELECT id, name, device_token FROM users WHERE id IN (:me, :peer)");
    $users->execute([':me' => $userId, ':peer' => $peerId]);
    $sender = null;
    $peer = null;
    foreach ($users->fetchAll() as $u) {
        if (intval($u['id']) === $userId) $sender = $u; else $peer = $u;
    }
    if ($peer && !empty($peer['device_token'])) {
        $preview = mb_strlen($body) > 120 ? mb_substr($body, 0, 117) . '…' : $body;
        $push = PushHelper::send(
            $peer['device_token'],
            $sender['name'] ?? 'New message',
            $preview,
            [
                'type'            => 'chat_message',
                'conversation_id' => $conversationId,
                'message_id'      => $messageId,
                'sender_id'       => $userId,
                'sender_name'     => $sender['name'] ?? '',
            ],
            'clarity_messages'
        );
    }

    ResponseHelper::success("Sent", ['message' => $message, 'push' => $push], 201);
} catch (PDOException $e) {
    if ($conn->inTransaction()) $conn->rollBack();
    ResponseHelper::error("Could not send message: " . $e->getMessage(), 500);
}
