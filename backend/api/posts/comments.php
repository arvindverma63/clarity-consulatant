<?php
/**
 * Comments on a thread, with one level of replies and an optional GIF or photo.
 * GET  /api/posts/comments.php?post_id=1&before_id=
 *      newest 30 top-level comments (returned oldest-first), each with its replies
 * GET  /api/posts/comments.php?post_id=1&sort=top&offset=
 *      most-liked top-level comments first, 30 per page
 * POST /api/posts/comments.php
 *      { "post_id": 1, "body": "Nice", "parent_id": 5,
 *        "gif_url": "<Giphy media URL>", "gif_w": 200, "gif_h": 150,   (or)
 *        "image_base64": "<GIF/JPG/PNG/WEBP from the phone>" }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/posts_helper.php';
require_once __DIR__ . '/../../helpers/image_host.php';

ResponseHelper::initCors();
$method = $_SERVER['REQUEST_METHOD'];
if ($method !== 'GET' && $method !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use GET or POST.", 405);
}

$auth = AuthHelper::requireAuth();
$userId = intval($auth['sub']);

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

const COMMENTS_PAGE = 30;

try {
    PostsHelper::ensureSchema($conn, $db->getDriver());

    if ($method === 'GET') {
        $postId = intval($_GET['post_id'] ?? 0);
        $beforeId = intval($_GET['before_id'] ?? 0);
        $top = ($_GET['sort'] ?? 'newest') === 'top';
        $post = PostsHelper::requirePost($conn, $postId);
        $authorId = intval($post['consultant_id']);

        $params = [':p' => $postId, ':cme' => $userId];
        $take = COMMENTS_PAGE + 1;
        if ($top) {
            // Most-liked first; page with offset.
            $offset = max(0, intval($_GET['offset'] ?? 0));
            $sql = "WHERE c.post_id = :p AND c.parent_id IS NULL ORDER BY like_count DESC, c.id DESC LIMIT $take OFFSET $offset";
        } else {
            $before = '';
            if ($beforeId > 0) {
                $before = "AND c.id < :before";
                $params[':before'] = $beforeId;
            }
            $sql = "WHERE c.post_id = :p AND c.parent_id IS NULL $before ORDER BY c.id DESC LIMIT $take";
        }
        $stmt = $conn->prepare(PostsHelper::commentSelect() . " $sql");
        $stmt->execute($params);
        $rows = $stmt->fetchAll();
        $hasMore = count($rows) > COMMENTS_PAGE;
        $rows = array_slice($rows, 0, COMMENTS_PAGE);
        if (!$top) $rows = array_reverse($rows); // newest page, shown oldest-first

        $replies = PostsHelper::repliesFor($conn, array_column($rows, 'id'), $userId, $authorId);
        $comments = [];
        foreach ($rows as $row) {
            $comments[] = PostsHelper::commentToApi($row, $userId, $authorId, $replies[intval($row['id'])] ?? []);
        }
        $counts = PostsHelper::counts($conn, $postId);
        ResponseHelper::success("Comments", [
            'comments' => $comments, 'has_more' => $hasMore, 'comment_count' => $counts['comment_count'],
            'sort' => $top ? 'top' : 'newest',
        ]);
    }

    $input = ResponseHelper::getJsonInput();
    $postId = intval($input['post_id'] ?? 0);
    $parentId = intval($input['parent_id'] ?? 0);
    $body = trim((string)($input['body'] ?? ''));
    $gifUrl = trim((string)($input['gif_url'] ?? ''));
    $imageBase64 = (string)($input['image_base64'] ?? '');

    if ($body === '' && $gifUrl === '' && $imageBase64 === '') {
        ResponseHelper::error("Comment is empty.", 422);
    }
    if (mb_strlen($body) > PostsHelper::COMMENT_MAX_LENGTH) {
        ResponseHelper::error("Comment is too long (max " . PostsHelper::COMMENT_MAX_LENGTH . " characters).", 422);
    }
    if ($gifUrl !== '' && !PostsHelper::isGiphyUrl($gifUrl)) {
        ResponseHelper::error("That GIF can't be attached.", 422);
    }

    $post = PostsHelper::requirePost($conn, $postId);
    $authorId = intval($post['consultant_id']);
    $user = PostsHelper::userRow($conn, $userId);

    // Replies are one level deep: a reply to a reply joins the same top-level comment.
    $parent = null;
    if ($parentId > 0) {
        $ps = $conn->prepare("SELECT id, post_id, user_id, parent_id FROM post_comments WHERE id = :id LIMIT 1");
        $ps->execute([':id' => $parentId]);
        $parent = $ps->fetch();
        if (!$parent || intval($parent['post_id']) !== $postId) {
            ResponseHelper::error("The comment you replied to was deleted.", 404);
        }
        $replyToUserId = intval($parent['user_id']);
        if (!empty($parent['parent_id'])) {
            $parentId = intval($parent['parent_id']);
        }
    }

    $image = null;
    if ($gifUrl !== '') {
        $image = ['url' => $gifUrl, 'width' => max(0, intval($input['gif_w'] ?? 0)), 'height' => max(0, intval($input['gif_h'] ?? 0))];
    } elseif ($imageBase64 !== '') {
        $image = ImageHost::uploadBase64($imageBase64);
    }

    $conn->prepare("INSERT INTO post_comments (post_id, user_id, parent_id, body, image_url, image_w, image_h, created_at)
                    VALUES (:p, :u, :par, :b, :iu, :iw, :ih, :t)")
         ->execute([
             ':p' => $postId, ':u' => $userId, ':par' => $parentId > 0 ? $parentId : null, ':b' => $body,
             ':iu' => $image['url'] ?? null, ':iw' => ($image['width'] ?? 0) ?: null, ':ih' => ($image['height'] ?? 0) ?: null,
             ':t' => PostsHelper::nowUtc(),
         ]);
    $commentId = intval($conn->lastInsertId());

    $stmt = $conn->prepare(PostsHelper::commentSelect() . " WHERE c.id = :id");
    $stmt->execute([':id' => $commentId, ':cme' => $userId]);
    $comment = PostsHelper::commentToApi($stmt->fetch(), $userId, $authorId);

    $preview = $body !== '' ? $body : 'GIF';
    if ($parent) {
        PostsHelper::notify($conn, $replyToUserId, $user, 'reply', $postId, $commentId, $preview);
    }
    if (!$parent || $replyToUserId !== $authorId) {
        PostsHelper::notify($conn, $authorId, $user, 'comment', $postId, $commentId, $preview);
    }

    $counts = PostsHelper::counts($conn, $postId);
    ResponseHelper::success("Comment added", ['comment' => $comment, 'comment_count' => $counts['comment_count']], 201);
} catch (PDOException $e) {
    ResponseHelper::error("Comments are unavailable right now: " . $e->getMessage(), 500);
}
