<?php
/**
 * Count a share of a thread (the app opens the phone's share sheet itself).
 * Endpoint: POST /api/posts/share.php
 * Body: { "post_id": 1 }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/posts_helper.php';

ResponseHelper::initCors();
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

AuthHelper::requireAuth();

$input = ResponseHelper::getJsonInput();
$postId = intval($input['post_id'] ?? 0);

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    PostsHelper::ensureSchema($conn, $db->getDriver());
    $post = PostsHelper::requirePost($conn, $postId);
    $conn->prepare("UPDATE posts SET share_count = share_count + 1 WHERE id = :id")->execute([':id' => $postId]);
    ResponseHelper::success("Shared", ['share_count' => intval($post['share_count']) + 1]);
} catch (PDOException $e) {
    ResponseHelper::error("Could not record share: " . $e->getMessage(), 500);
}
