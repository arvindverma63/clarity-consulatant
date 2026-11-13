<?php
/**
 * Like or unlike a thread.
 * Endpoint: POST /api/posts/like.php
 * Body: { "post_id": 1, "liked": true }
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
$liked = filter_var($input['liked'] ?? true, FILTER_VALIDATE_BOOLEAN);

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    PostsHelper::ensureSchema($conn, $db->getDriver());
    $post = PostsHelper::requirePost($conn, $postId);

    if ($liked) {
        $exists = $conn->prepare("SELECT 1 FROM post_likes WHERE post_id = :p AND user_id = :u LIMIT 1");
        $exists->execute([':p' => $postId, ':u' => $userId]);
        if (!$exists->fetchColumn()) {
            try {
                $conn->prepare("INSERT INTO post_likes (post_id, user_id, created_at) VALUES (:p, :u, :t)")
                     ->execute([':p' => $postId, ':u' => $userId, ':t' => PostsHelper::nowUtc()]);
            } catch (PDOException $e) {
                // Two taps raced; the like is already saved.
            }
            PostsHelper::notify($conn, $post['consultant_id'], PostsHelper::userRow($conn, $userId), 'like', $postId,
                null, $post['body'] !== '' ? $post['body'] : 'Photo');
        }
    } else {
        $conn->prepare("DELETE FROM post_likes WHERE post_id = :p AND user_id = :u")
             ->execute([':p' => $postId, ':u' => $userId]);
    }

    $counts = PostsHelper::counts($conn, $postId);
    ResponseHelper::success($liked ? "Liked" : "Like removed", ['liked' => $liked, 'like_count' => $counts['like_count']]);
} catch (PDOException $e) {
    ResponseHelper::error("Could not update like: " . $e->getMessage(), 500);
}
