<?php
/**
 * Who liked a thread, most recent first.
 * Endpoint: GET /api/posts/likes.php?post_id=1
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/posts_helper.php';

ResponseHelper::initCors();
if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    ResponseHelper::error("Method Not Allowed. Use GET.", 405);
}

$auth = AuthHelper::requireAuth();
$userId = intval($auth['sub']);
$postId = intval($_GET['post_id'] ?? 0);

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    PostsHelper::ensureSchema($conn, $db->getDriver());
    PostsHelper::requirePost($conn, $postId);

    $stmt = $conn->prepare("SELECT " . PostsHelper::userColumns() . "
        FROM post_likes l JOIN users u ON u.id = l.user_id
        WHERE l.post_id = :p ORDER BY l.created_at DESC LIMIT 300");
    $stmt->execute([':me' => $userId, ':p' => $postId]);

    $users = [];
    foreach ($stmt->fetchAll() as $row) {
        $users[] = PostsHelper::userToApi($row, $userId);
    }
    ResponseHelper::success("Likes", ['users' => $users]);
} catch (PDOException $e) {
    ResponseHelper::error("Could not load likes: " . $e->getMessage(), 500);
}
