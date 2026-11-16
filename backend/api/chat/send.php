<?php
/**
 * Send a chat message (text and/or one photo). Saved in our database; photos are hosted on imgbb
 * (or our server as a fallback). The recipient gets an FCM push.
 * Endpoint: POST /api/chat/send.php
 * Body: { "conversation_id": 1, "body": "Hello", "image_base64": "<optional base64 JPG/PNG/WEBP/GIF>" }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/chat_helper.php';
require_once __DIR__ . '/../../helpers/moderation_helper.php';
require_once __DIR__ . '/../../helpers/image_host.php';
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
$imageBase64 = (string)($input['image_base64'] ?? '');

if ($body === '' && $imageBase64 === '') {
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
    ModerationHelper::ensureSchema($conn, $db->getDriver());
    $conv = ChatHelper::requireMembership($conn, $conversationId, $userId);

    // Check for abusive or adult/explicit content
    if ($body !== '') {
        $modCheck = ModerationHelper::checkText($body);
        if ($modCheck['is_violation']) {
            $isClient = ChatHelper::isClient($conv, $userId);
            $peerId = intval($isClient ? $conv['consultant_id'] : $conv['client_id']);

            ModerationHelper::logReport($conn, [
                'reporter_id'     => 0, // Automated detection
                'offender_id'     => $userId,
                'type'            => 'chat_text',
                'reason'          => ucfirst($modCheck['category']) . ' violation: ' . $modCheck['reason'],
                'content_snippet' => $body,
                'room_id'         => null,
            ]);

            ResponseHelper::error("⚠️ Message blocked: " . $modCheck['reason'] . " This violation has been reported to the admin team.", 422);
        }
    }

    $block = ChatHelper::blockState($conv, $userId);
    if ($block['blocked_by_me']) {
        ResponseHelper::error("You blocked this contact. Unblock to send a message.", 403);
    }
    if ($block['blocked_by_peer']) {
        ResponseHelper::error("You can't send messages to this chat.", 403);
    }

    $requestStatus = $conv['request_status'] ?? 'accepted';
    $requestedBy = $conv['requested_by'] !== null ? intval($conv['requested_by']) : null;

    if ($requestStatus === 'declined') {
        ResponseHelper::error("This chat request was declined.", 403);
    }

    if ($requestStatus === 'pending') {
        if ($userId === $requestedBy) {
            $cntStmt = $conn->prepare("SELECT COUNT(*) FROM chat_messages WHERE conversation_id = :c AND sender_id = :s");
            $cntStmt->execute([':c' => $conversationId, ':s' => $userId]);
            if (intval($cntStmt->fetchColumn()) >= 1) {
                ResponseHelper::error("Chat request is pending approval. You can send more messages once accepted.", 403);
            }
        }
    }

    $image = $imageBase64 !== '' ? ImageHost::uploadBase64($imageBase64) : null;

    $isClient = ChatHelper::isClient($conv, $userId);
    $peerId = intval($isClient ? $conv['consultant_id'] : $conv['client_id']);
    $peerUnreadCol = $isClient ? 'consultant_unread' : 'client_unread';
    $now = ChatHelper::nowUtc();

    $newRequestStatus = $requestStatus;
    $newRequestedBy = $requestedBy;
    $isNewRequest = false;

    if ($requestStatus === 'none') {
        $newRequestStatus = 'pending';
        $newRequestedBy = $userId;
        $isNewRequest = true;
    } elseif ($requestStatus === 'pending' && $userId !== $requestedBy) {
        $newRequestStatus = 'accepted';
    }

    $conn->beginTransaction();
    $conn->prepare("INSERT INTO chat_messages (conversation_id, sender_id, body, image_url, image_w, image_h, created_at)
                    VALUES (:c, :s, :b, :u, :w, :h, :t)")
         ->execute([
             ':c' => $conversationId, ':s' => $userId, ':b' => $body,
             ':u' => $image['url'] ?? null, ':w' => $image['width'] ?? null, ':h' => $image['height'] ?? null,
             ':t' => $now,
         ]);
    $messageId = intval($conn->lastInsertId());

    $updateFields = [
        'last_message = :b',
        'last_sender_id = :s',
        'last_message_at = :t',
        "$peerUnreadCol = $peerUnreadCol + 1",
        'request_status = :rs',
    ];
    $updateParams = [
        ':b' => ChatHelper::preview($body, $image !== null),
        ':s' => $userId,
        ':t' => $now,
        ':rs' => $newRequestStatus,
        ':c' => $conversationId,
    ];

    if ($newRequestStatus === 'pending') {
        $updateFields[] = 'requested_by = :rb';
        $updateFields[] = 'requested_at = :ra';
        $updateParams[':rb'] = $newRequestedBy;
        $updateParams[':ra'] = (!empty($conv['requested_at']) && $conv['requested_at'] !== '0000-00-00 00:00:00') ? $conv['requested_at'] : $now;
    } elseif ($newRequestStatus === 'accepted') {
        if (empty($conv['responded_at']) || $conv['responded_at'] === '0000-00-00 00:00:00') {
            $updateFields[] = 'responded_at = :resp_t';
            $updateParams[':resp_t'] = $now;
        }
    }

    $setSql = implode(', ', $updateFields);
    $conn->prepare("UPDATE chat_conversations SET $setSql WHERE id = :c")->execute($updateParams);
    $conn->commit();

    $message = ChatHelper::messageToApi([
        'id' => $messageId, 'conversation_id' => $conversationId, 'sender_id' => $userId, 'body' => $body,
        'image_url' => $image['url'] ?? null, 'image_w' => $image['width'] ?? null, 'image_h' => $image['height'] ?? null,
        'deleted_at' => null, 'created_at' => $now,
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
        $text = $image ? ($body !== '' ? '📷 ' . $body : '📷 Photo') : $body;
        $preview = mb_strlen($text) > 120 ? mb_substr($text, 0, 117) . '…' : $text;
        $pushTitle = $isNewRequest ? (($sender['name'] ?? 'User') . ' sent a chat request') : ($sender['name'] ?? 'New message');
        $push = PushHelper::send(
            $peer['device_token'],
            $pushTitle,
            $preview,
            [
                'type'            => $isNewRequest ? 'chat_request' : 'chat_message',
                'conversation_id' => $conversationId,
                'message_id'      => $messageId,
                'sender_id'       => $userId,
                'sender_name'     => $sender['name'] ?? '',
            ],
            'clarity_messages'
        );
    }

    ResponseHelper::success("Sent", [
        'message'        => $message,
        'push'           => $push,
        'image_host'     => $image['host'] ?? null,
        'request_status' => $newRequestStatus,
        'is_requester'   => $newRequestedBy === $userId,
    ], 201);
} catch (PDOException $e) {
    if ($conn->inTransaction()) $conn->rollBack();
    ResponseHelper::error("Could not send message: " . $e->getMessage(), 500);
}
