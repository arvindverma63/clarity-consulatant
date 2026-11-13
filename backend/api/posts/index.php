<?php
/**
 * Threads feed, newest first.
 * Endpoint: GET /api/posts/index.php?before_id=&consultant_id=&mine=1
 *   before_id      page older threads
 *   consultant_id  only this consultant's threads
 *   mine=1         only the signed-in consultant's threads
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

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    PostsHelper::ensureSchema($conn, $db->getDriver());

    $filters = ['before_id' => intval($_GET['before_id'] ?? 0)];
    if (!empty($_GET['mine'])) {
        $filters['consultant_id'] = $userId;
    } elseif (!empty($_GET['consultant_id'])) {
        $filters['consultant_id'] = intval($_GET['consultant_id']);
    }

    $rows = PostsHelper::fetchPosts($conn, $userId, $filters);
    $hasMore = count($rows) > PostsHelper::PAGE_SIZE;
    $rows = array_slice($rows, 0, PostsHelper::PAGE_SIZE);

    $posts = [];
    foreach ($rows as $row) {
        $posts[] = PostsHelper::postToApi($row, $userId);
    }

    ResponseHelper::success("Threads", ['posts' => $posts, 'has_more' => $hasMore]);
} catch (PDOException $e) {
    ResponseHelper::error("Could not load threads: " . $e->getMessage(), 500);
}
