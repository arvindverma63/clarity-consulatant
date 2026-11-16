<?php
/**
 * Messages in a conversation (oldest first). Also marks the conversation read for the caller.
 * Endpoint: GET /api/chat/messages.php?conversation_id=1[&after_id=120][&before_id=80][&since=2026-11-07T10:00:00Z][&limit=50]
 *   after_id  -> only newer messages (polling)
 *   before_id -> older page (scrolling up)
 *   since     -> also return ids deleted for everyone since this server time (polling)
 * Messages the caller deleted "for me" are never returned.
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
$since = trim($_GET['since'] ?? '');
$sinceDb = preg_match('/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/', $since) ? str_replace(['T', 'Z'], [' ', ''], $since) : null;

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    ChatHelper::ensureSchema($conn, $db->getDriver());
    $conv = ChatHelper::requireMembership($conn, $conversationId, $userId);
    $isClient = ChatHelper::isClient($conv, $userId);
    $hiddenCol = $isClient ? 'hidden_client' : 'hidden_consultant';
    $serverTime = ChatHelper::nowUtc();

    if ($afterId > 0) {
        $stmt = $conn->prepare("SELECT * FROM chat_messages WHERE conversation_id = :c AND id > :a AND $hiddenCol = 0 ORDER BY id ASC LIMIT $limit");
        $stmt->execute([':c' => $conversationId, ':a' => $afterId]);
        $rows = $stmt->fetchAll();
    } else {
        $sql = "SELECT * FROM chat_messages WHERE conversation_id = :c AND $hiddenCol = 0" . ($beforeId > 0 ? " AND id < :b" : "") . " ORDER BY id DESC LIMIT $limit";
        $stmt = $conn->prepare($sql);
        $params = [':c' => $conversationId];
        if ($beforeId > 0) $params[':b'] = $beforeId;
        $stmt->execute($params);
        $rows = array_reverse($stmt->fetchAll());
    }

    $deletedIds = [];
    if ($sinceDb) {
        $d = $conn->prepare("SELECT id FROM chat_messages WHERE conversation_id = :c AND deleted_at IS NOT NULL AND deleted_at >= :s");
        $d->execute([':c' => $conversationId, ':s' => $sinceDb]);
        $deletedIds = array_map('intval', $d->fetchAll(PDO::FETCH_COLUMN));
    }

    // Mark read for this user.
    $col = $isClient ? 'client_unread' : 'consultant_unread';
    if (intval($conv[$col]) > 0) {
        $conn->prepare("UPDATE chat_conversations SET $col = 0 WHERE id = :id")->execute([':id' => $conversationId]);
    }

    $block = ChatHelper::blockState($conv, $userId);
    $reqStatus = $conv['request_status'] ?? 'accepted';
    $reqBy = $conv['requested_by'] !== null ? intval($conv['requested_by']) : null;
    $isRequester = $reqBy !== null && $reqBy === $userId;

    $canSend = !$block['blocked_by_me'] && !$block['blocked_by_peer'];
    if ($reqStatus === 'declined') {
        $canSend = false;
    } elseif ($reqStatus === 'pending') {
        if ($isRequester) {
            $cntStmt = $conn->prepare("SELECT COUNT(*) FROM chat_messages WHERE conversation_id = :c AND sender_id = :s");
            $cntStmt->execute([':c' => $conversationId, ':s' => $userId]);
            if (intval($cntStmt->fetchColumn()) >= 1) {
                $canSend = false;
            }
        } else {
            $canSend = false;
        }
    }

    ResponseHelper::success("Messages", [
        'messages'              => array_map(['ChatHelper', 'messageToApi'], $rows),
        'has_more'              => $afterId === 0 && count($rows) === $limit,
        'deleted_ids'           => $deletedIds,
        'server_time'           => ChatHelper::iso($serverTime),
        'blocked_by_me'         => $block['blocked_by_me'],
        'can_send'              => $canSend,
        'request_status'        => $reqStatus,
        'requested_by'          => $reqBy,
        'is_requester'          => $isRequester,
        'delete_window_seconds' => ChatHelper::DELETE_WINDOW,
    ]);
} catch (PDOException $e) {
    ResponseHelper::error("Could not load messages: " . $e->getMessage(), 500);
}
