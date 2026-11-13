<?php
/**
 * A professional's public thread profile: who they are, thread and follower counts.
 * Endpoint: GET /api/posts/profile.php?user_id=3   (user_id defaults to me)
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

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    PostsHelper::ensureSchema($conn, $db->getDriver());

    $stmt = $conn->prepare("SELECT id, name, avatar, title, category, bio, role, is_online FROM users WHERE id = :id LIMIT 1");
    $stmt->execute([':id' => $targetId]);
    $user = $stmt->fetch();
    if (!$user) {
        ResponseHelper::error("Profile not found.", 404);
    }

    $posts = $conn->prepare("SELECT COUNT(*) FROM posts WHERE consultant_id = :u AND deleted_at IS NULL");
    $posts->execute([':u' => $targetId]);
    $mine = $conn->prepare("SELECT 1 FROM follows WHERE follower_id = :me AND following_id = :u LIMIT 1");
    $mine->execute([':me' => $userId, ':u' => $targetId]);
    $counts = PostsHelper::followCounts($conn, $targetId);

    ResponseHelper::success("Profile", ['profile' => [
        'id'              => intval($user['id']),
        'name'            => $user['name'] ?? '',
        'avatar'          => $user['avatar'] ?: null,
        'title'           => $user['title'] ?: null,
        'category'        => $user['category'] ?: null,
        'bio'             => $user['bio'] ?: null,
        'role'            => $user['role'],
        'is_online'       => intval($user['is_online']),
        'post_count'      => intval($posts->fetchColumn()),
        'follower_count'  => $counts['follower_count'],
        'following_count' => $counts['following_count'],
        'is_following'    => (bool)$mine->fetchColumn(),
        'is_me'           => $targetId === $userId,
    ]]);
} catch (PDOException $e) {
    ResponseHelper::error("Could not load the profile: " . $e->getMessage(), 500);
}
