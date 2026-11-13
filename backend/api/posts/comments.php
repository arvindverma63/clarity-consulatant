<?php
/**
 * Comments on a thread.
 * GET  /api/posts/comments.php?post_id=1&before_id=   newest 30 (returned oldest-first), page with before_id
 * POST /api/posts/comments.php  { "post_id": 1, "body": "Nice" }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/posts_helper.php';
require_once __DIR__ . '/../../helpers/push_helper.php';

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

const COMMENTS_PAGE = 30;
$commentSelect = "SELECT c.*, u.name AS user_name, u.avatar AS user_avatar, u.role AS user_role
                  FROM post_comments c JOIN users u ON u.id = c.user_id";

try {
    PostsHelper::ensureSchema($conn, $db->getDriver());

    if ($method === 'GET') {
        $postId = intval($_GET['post_id'] ?? 0);
        $beforeId = intval($_GET['before_id'] ?? 0);
        $post = PostsHelper::requirePost($conn, $postId);

        $params = [':p' => $postId];
        $before = '';
        if ($beforeId > 0) {
            $before = "AND c.id < :before";
            $params[':before'] = $beforeId;
        }
        $take = COMMENTS_PAGE + 1;
        $stmt = $conn->prepare("$commentSelect WHERE c.post_id = :p $before ORDER BY c.id DESC LIMIT $take");
        $stmt->execute($params);
        $rows = $stmt->fetchAll();
        $hasMore = count($rows) > COMMENTS_PAGE;
        $rows = array_reverse(array_slice($rows, 0, COMMENTS_PAGE));

        $comments = [];
        foreach ($rows as $row) {
            $comments[] = PostsHelper::commentToApi($row, $userId, $post['consultant_id']);
        }
        $counts = PostsHelper::counts($conn, $postId);
        ResponseHelper::success("Comments", [
            'comments' => $comments, 'has_more' => $hasMore, 'comment_count' => $counts['comment_count'],
        ]);
    }

    $input = ResponseHelper::getJsonInput();
    $postId = intval($input['post_id'] ?? 0);
    $body = trim((string)($input['body'] ?? ''));
    if ($body === '') {
        ResponseHelper::error("Comment is empty.", 422);
    }
    if (mb_strlen($body) > PostsHelper::COMMENT_MAX_LENGTH) {
        ResponseHelper::error("Comment is too long (max " . PostsHelper::COMMENT_MAX_LENGTH . " characters).", 422);
    }

    $post = PostsHelper::requirePost($conn, $postId);
    $user = PostsHelper::userRow($conn, $userId);

    $conn->prepare("INSERT INTO post_comments (post_id, user_id, body, created_at) VALUES (:p, :u, :b, :t)")
         ->execute([':p' => $postId, ':u' => $userId, ':b' => $body, ':t' => PostsHelper::nowUtc()]);
    $commentId = intval($conn->lastInsertId());

    $stmt = $conn->prepare("$commentSelect WHERE c.id = :id");
    $stmt->execute([':id' => $commentId]);
    $comment = PostsHelper::commentToApi($stmt->fetch(), $userId, $post['consultant_id']);

    // Tell the author (best effort; the comment is already saved).
    $authorId = intval($post['consultant_id']);
    if ($authorId !== $userId) {
        $author = PostsHelper::userRow($conn, $authorId);
        if (!empty($author['device_token'])) {
            $preview = mb_strlen($body) > 120 ? mb_substr($body, 0, 117) . '…' : $body;
            PushHelper::send(
                $author['device_token'],
                $user['name'] . ' commented on your thread',
                $preview,
                ['type' => 'post_comment', 'post_id' => $postId, 'comment_id' => $commentId],
                'clarity_messages'
            );
        }
    }

    $counts = PostsHelper::counts($conn, $postId);
    ResponseHelper::success("Comment added", ['comment' => $comment, 'comment_count' => $counts['comment_count']], 201);
} catch (PDOException $e) {
    ResponseHelper::error("Could not load comments: " . $e->getMessage(), 500);
}
