<?php
/**
 * Publish a thread (consultants only): text and/or one photo.
 * Endpoint: POST /api/posts/create.php
 * Body: { "body": "Hello", "image_base64": "<optional base64 JPG/PNG/WEBP/GIF>" }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/posts_helper.php';
require_once __DIR__ . '/../../helpers/image_host.php';

ResponseHelper::initCors();
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$auth = AuthHelper::requireAuth();
$userId = intval($auth['sub']);

$input = ResponseHelper::getJsonInput();
$body = trim((string)($input['body'] ?? ''));
$imageBase64 = (string)($input['image_base64'] ?? '');

if ($body === '' && $imageBase64 === '') {
    ResponseHelper::error("Write something or add a photo.", 422);
}
if (mb_strlen($body) > PostsHelper::MAX_LENGTH) {
    ResponseHelper::error("Thread is too long (max " . PostsHelper::MAX_LENGTH . " characters).", 422);
}

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    PostsHelper::ensureSchema($conn, $db->getDriver());

    $user = PostsHelper::userRow($conn, $userId);
    if ($user['role'] !== 'consultant') {
        ResponseHelper::error("Only consultants can post threads.", 403);
    }

    $image = $imageBase64 !== '' ? ImageHost::uploadBase64($imageBase64) : null;

    $conn->prepare("INSERT INTO posts (consultant_id, body, image_url, image_w, image_h, created_at)
                    VALUES (:c, :b, :u, :w, :h, :t)")
         ->execute([
             ':c' => $userId, ':b' => $body,
             ':u' => $image['url'] ?? null, ':w' => $image['width'] ?? null, ':h' => $image['height'] ?? null,
             ':t' => PostsHelper::nowUtc(),
         ]);
    $postId = intval($conn->lastInsertId());

    $rows = PostsHelper::fetchPosts($conn, $userId, ['post_id' => $postId], 1);
    $preview = $body !== '' ? $body : 'Photo';
    PostsHelper::notifyFollowersOfNewPost($conn, $user, $postId, $preview);

    // Answer the author now; pushing to followers can take a while.
    ignore_user_abort(true);
    http_response_code(201);
    echo json_encode([
        'status' => 'success', 'success' => true, 'message' => 'Thread posted',
        'data' => ['post' => PostsHelper::postToApi($rows[0], $userId)],
    ], JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
    if (function_exists('fastcgi_finish_request')) {
        fastcgi_finish_request();
    } elseif (function_exists('litespeed_finish_request')) {
        litespeed_finish_request();
    }
    PostsHelper::pushNewPostToFollowers($conn, $user, $postId, $preview);
    exit;
} catch (PDOException $e) {
    ResponseHelper::error("Could not post thread: " . $e->getMessage(), 500);
}
