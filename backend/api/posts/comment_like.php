<?php
/**
 * Like or unlike a comment (or a reply).
 * Endpoint: POST /api/posts/comment_like.php
 * Body: { "comment_id": 5, "liked": true }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/posts_helper.php';

ResponseHelper::initCors();
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$auth = AuthHelper::requireAuth();
$userId = intval($auth['sub']);

$input = ResponseHelper::getJsonInput();
$commentId = intval($input['comment_id'] ?? 0);
$liked = filter_var($input['liked'] ?? true, FILTER_VALIDATE_BOOLEAN);

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    PostsHelper::ensureSchema($conn, $db->getDriver());

    $stmt = $conn->prepare("SELECT c.id, c.post_id, c.user_id, c.body FROM post_comments c
                            JOIN posts p ON p.id = c.post_id AND p.deleted_at IS NULL
                            WHERE c.id = :id LIMIT 1");
    $stmt->execute([':id' => $commentId]);
    $comment = $stmt->fetch();
    if (!$comment) {
        ResponseHelper::error("This comment is no longer available.", 404);
    }

    if ($liked) {
        $exists = $conn->prepare("SELECT 1 FROM comment_likes WHERE comment_id = :c AND user_id = :u LIMIT 1");
        $exists->execute([':c' => $commentId, ':u' => $userId]);
        if (!$exists->fetchColumn()) {
            try {
                $conn->prepare("INSERT INTO comment_likes (comment_id, user_id, created_at) VALUES (:c, :u, :t)")
                     ->execute([':c' => $commentId, ':u' => $userId, ':t' => PostsHelper::nowUtc()]);
            } catch (PDOException $e) {
                // Two taps raced; the like is already saved.
            }
            PostsHelper::notify($conn, $comment['user_id'], PostsHelper::userRow($conn, $userId), 'comment_like',
                intval($comment['post_id']), $commentId, $comment['body'] !== '' ? $comment['body'] : 'GIF');
        }
    } else {
        $conn->prepare("DELETE FROM comment_likes WHERE comment_id = :c AND user_id = :u")
             ->execute([':c' => $commentId, ':u' => $userId]);
    }

    $count = $conn->prepare("SELECT COUNT(*) FROM comment_likes WHERE comment_id = :c");
    $count->execute([':c' => $commentId]);
    ResponseHelper::success($liked ? "Liked" : "Like removed", ['liked' => $liked, 'like_count' => intval($count->fetchColumn())]);
} catch (PDOException $e) {
    ResponseHelper::error("Could not update like: " . $e->getMessage(), 500);
}
