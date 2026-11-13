<?php
/**
 * Followers of a user, or the consultants a user follows. Most recent first.
 * Endpoint: GET /api/posts/follows.php?user_id=3&type=followers|following   (user_id defaults to me)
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
$targetId = intval($_GET['user_id'] ?? 0) ?: $userId;
$followers = ($_GET['type'] ?? 'followers') !== 'following';

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    PostsHelper::ensureSchema($conn, $db->getDriver());

    // followers: people who follow the target; following: people the target follows.
    $join = $followers ? "u.id = f.follower_id" : "u.id = f.following_id";
    $match = $followers ? "f.following_id = :t" : "f.follower_id = :t";
    $stmt = $conn->prepare("SELECT " . PostsHelper::userColumns() . "
        FROM follows f JOIN users u ON $join
        WHERE $match ORDER BY f.created_at DESC LIMIT 300");
    $stmt->execute([':me' => $userId, ':t' => $targetId]);

    $users = [];
    foreach ($stmt->fetchAll() as $row) {
        $users[] = PostsHelper::userToApi($row, $userId);
    }
    ResponseHelper::success($followers ? "Followers" : "Following", ['users' => $users]);
} catch (PDOException $e) {
    ResponseHelper::error("Could not load the list: " . $e->getMessage(), 500);
}
