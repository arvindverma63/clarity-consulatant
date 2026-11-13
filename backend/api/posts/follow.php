<?php
/**
 * Follow or unfollow a consultant.
 * Endpoint: POST /api/posts/follow.php
 * Body: { "user_id": 3, "follow": true }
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
$targetId = intval($input['user_id'] ?? 0);
$follow = filter_var($input['follow'] ?? true, FILTER_VALIDATE_BOOLEAN);

if ($targetId === $userId) {
    ResponseHelper::error("You can't follow yourself.", 422);
}

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    PostsHelper::ensureSchema($conn, $db->getDriver());

    $ts = $conn->prepare("SELECT id, role FROM users WHERE id = :id LIMIT 1");
    $ts->execute([':id' => $targetId]);
    $target = $ts->fetch();
    if (!$target || $target['role'] !== 'consultant') {
        ResponseHelper::error("Only consultants can be followed.", 404);
    }

    if ($follow) {
        $exists = $conn->prepare("SELECT 1 FROM follows WHERE follower_id = :f AND following_id = :t LIMIT 1");
        $exists->execute([':f' => $userId, ':t' => $targetId]);
        if (!$exists->fetchColumn()) {
            try {
                $conn->prepare("INSERT INTO follows (follower_id, following_id, created_at) VALUES (:f, :t, :now)")
                     ->execute([':f' => $userId, ':t' => $targetId, ':now' => PostsHelper::nowUtc()]);
            } catch (PDOException $e) {
                // Two taps raced; the follow is already saved.
            }
            PostsHelper::notify($conn, $targetId, PostsHelper::userRow($conn, $userId), 'follow');
        }
    } else {
        $conn->prepare("DELETE FROM follows WHERE follower_id = :f AND following_id = :t")
             ->execute([':f' => $userId, ':t' => $targetId]);
    }

    $counts = PostsHelper::followCounts($conn, $targetId);
    ResponseHelper::success($follow ? "Following" : "Unfollowed", [
        'following' => $follow, 'follower_count' => $counts['follower_count'],
    ]);
} catch (PDOException $e) {
    ResponseHelper::error("Could not update follow: " . $e->getMessage(), 500);
}
