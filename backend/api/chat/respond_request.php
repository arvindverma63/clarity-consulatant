<?php
/**
 * Accept or decline an incoming chat request.
 * Endpoint: POST /api/chat/respond_request.php
 * Body: { "conversation_id": 1, "action": "accept" }  // or "decline"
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
$action = strtolower(trim((string)($input['action'] ?? '')));

if ($conversationId <= 0) {
    ResponseHelper::error("Invalid conversation.", 422);
}
if ($action !== 'accept' && $action !== 'decline') {
    ResponseHelper::error("Action must be 'accept' or 'decline'.", 422);
}

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    ChatHelper::ensureSchema($conn, $db->getDriver());
    $conv = ChatHelper::requireMembership($conn, $conversationId, $userId);

    $requestedBy = $conv['requested_by'] !== null ? intval($conv['requested_by']) : null;
    $requestStatus = $conv['request_status'] ?? 'accepted';

    if ($requestedBy !== null && $requestedBy === $userId) {
        ResponseHelper::error("You cannot respond to your own chat request.", 403);
    }

    $newStatus = ($action === 'accept') ? 'accepted' : 'declined';
    $now = ChatHelper::nowUtc();

    $conn->prepare("UPDATE chat_conversations SET request_status = :s, responded_at = :t WHERE id = :id")
         ->execute([':s' => $newStatus, ':t' => $now, ':id' => $conversationId]);

    // Send push notification to requester if accepted
    if ($newStatus === 'accepted' && $requestedBy) {
        $uStmt = $conn->prepare("SELECT id, name, device_token FROM users WHERE id IN (:me, :req)");
        $uStmt->execute([':me' => $userId, ':req' => $requestedBy]);
        $responder = null;
        $requester = null;
        foreach ($uStmt->fetchAll() as $u) {
            if (intval($u['id']) === $userId) $responder = $u; else $requester = $u;
        }

        if ($requester && !empty($requester['device_token'])) {
            $responderName = $responder['name'] ?? 'Contact';
            PushHelper::send(
                $requester['device_token'],
                "{$responderName} accepted your chat request",
                "You can now send messages to {$responderName}.",
                [
                    'type'            => 'chat_request_accepted',
                    'conversation_id' => $conversationId,
                    'responder_id'    => $userId,
                    'responder_name'  => $responderName,
                ],
                'clarity_messages'
            );
        }
    }

    $stmt = $conn->prepare(ChatHelper::conversationSelect() . " WHERE c.id = :id");
    $stmt->execute([':me' => $userId, ':id' => $conversationId]);
    $updated = $stmt->fetch();

    ResponseHelper::success("Request " . ($newStatus === 'accepted' ? "accepted" : "declined"), [
        'conversation' => ChatHelper::conversationToApi($updated, $userId),
        'request_status' => $newStatus,
    ]);
} catch (PDOException $e) {
    ResponseHelper::error("Could not respond to chat request: " . $e->getMessage(), 500);
}

