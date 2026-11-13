<?php
/**
 * Thread activity for the signed-in user: likes, comments, replies, new followers, new threads
 * from consultants they follow.
 * GET  /api/posts/notifications.php?before_id=     newest 40 + unread_count
 * GET  /api/posts/notifications.php?count_only=1   just unread_count (for the badge)
 * POST /api/posts/notifications.php                marks everything read
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/posts_helper.php';

ResponseHelper::initCors();
$method = $_SERVER['REQUEST_METHOD'];
if ($method !== 'GET' && $method !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use GET or POST.", 405);
}

$auth = AuthHelper::requireAuth();
$userId = intval($auth['sub']);

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

const NOTIFICATIONS_PAGE = 40;

try {
    PostsHelper::ensureSchema($conn, $db->getDriver());

    if ($method === 'POST') {
        $conn->prepare("UPDATE notifications SET read_at = :t WHERE user_id = :u AND read_at IS NULL")
             ->execute([':t' => PostsHelper::nowUtc(), ':u' => $userId]);
        ResponseHelper::success("Marked as read", ['unread_count' => 0]);
    }

    $unread = $conn->prepare("SELECT COUNT(*) FROM notifications WHERE user_id = :u AND read_at IS NULL");
    $unread->execute([':u' => $userId]);
    $unreadCount = intval($unread->fetchColumn());

    if (!empty($_GET['count_only'])) {
        ResponseHelper::success("Unread", ['unread_count' => $unreadCount]);
    }

    $params = [':u' => $userId];
    $before = '';
    $beforeId = intval($_GET['before_id'] ?? 0);
    if ($beforeId > 0) {
        $before = "AND n.id < :before";
        $params[':before'] = $beforeId;
    }
    $take = NOTIFICATIONS_PAGE + 1;
    $stmt = $conn->prepare("
        SELECT n.*, a.name AS actor_name, a.avatar AS actor_avatar, a.role AS actor_role
        FROM notifications n JOIN users a ON a.id = n.actor_id
        WHERE n.user_id = :u $before ORDER BY n.id DESC LIMIT $take");
    $stmt->execute($params);
    $rows = $stmt->fetchAll();
    $hasMore = count($rows) > NOTIFICATIONS_PAGE;

    $items = [];
    foreach (array_slice($rows, 0, NOTIFICATIONS_PAGE) as $n) {
        $items[] = [
            'id'         => intval($n['id']),
            'type'       => $n['type'],
            'text'       => PostsHelper::notificationText($n['type']),
            'actor' => [
                'id'     => intval($n['actor_id']),
                'name'   => $n['actor_name'] ?? '',
                'avatar' => $n['actor_avatar'] ?? null,
                'role'   => $n['actor_role'] ?? 'client',
            ],
            'post_id'    => empty($n['post_id']) ? null : intval($n['post_id']),
            'preview'    => $n['preview'] ?: null,
            'read'       => !empty($n['read_at']),
            'created_at' => PostsHelper::iso($n['created_at']),
        ];
    }

    ResponseHelper::success("Notifications", [
        'notifications' => $items, 'has_more' => $hasMore, 'unread_count' => $unreadCount,
    ]);
} catch (PDOException $e) {
    ResponseHelper::error("Could not load notifications: " . $e->getMessage(), 500);
}
