<?php
/**
 * Delete a thread (its author) or a comment (its writer, or the thread's author).
 * Endpoint: POST /api/posts/delete.php
 * Body: { "post_id": 1 }  or  { "comment_id": 5 }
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
$postId = intval($input['post_id'] ?? 0);
$commentId = intval($input['comment_id'] ?? 0);

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    PostsHelper::ensureSchema($conn, $db->getDriver());

    if ($commentId > 0) {
        $stmt = $conn->prepare("SELECT c.id, c.post_id, c.user_id, p.consultant_id
                                FROM post_comments c JOIN posts p ON p.id = c.post_id WHERE c.id = :id LIMIT 1");
        $stmt->execute([':id' => $commentId]);
        $comment = $stmt->fetch();
        if (!$comment) {
            ResponseHelper::error("Comment not found.", 404);
        }
        if (intval($comment['user_id']) !== $userId && intval($comment['consultant_id']) !== $userId) {
            ResponseHelper::error("You can't delete this comment.", 403);
        }
        // Replies go with the comment they belong to.
        $conn->prepare("DELETE FROM post_comments WHERE id = :id OR parent_id = :pid")
             ->execute([':id' => $commentId, ':pid' => $commentId]);
        $counts = PostsHelper::counts($conn, intval($comment['post_id']));
        ResponseHelper::success("Comment deleted", ['comment_count' => $counts['comment_count']]);
    }

    $post = PostsHelper::requirePost($conn, $postId);
    if (intval($post['consultant_id']) !== $userId) {
        ResponseHelper::error("You can only delete your own threads.", 403);
    }
    $conn->prepare("UPDATE posts SET deleted_at = :t, deleted_by = 'author' WHERE id = :id")
         ->execute([':t' => PostsHelper::nowUtc(), ':id' => $postId]);
    ResponseHelper::success("Thread deleted", ['post_id' => $postId]);
} catch (PDOException $e) {
    ResponseHelper::error("Could not delete: " . $e->getMessage(), 500);
}
