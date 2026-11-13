<?php
/**
 * Threads: public posts written by consultants. Any signed-in user can like, comment and share.
 * Stored in our own database; photos go through ImageHost (imgbb). Times are UTC.
 */

require_once __DIR__ . '/response.php';

class PostsHelper {
    const MAX_LENGTH = 2000;
    const COMMENT_MAX_LENGTH = 500;
    const PAGE_SIZE = 20;

    private static $migrated = false;

    public static function ensureSchema($conn, $driver) {
        if (self::$migrated) return;

        if ($driver === 'sqlite') {
            $conn->exec("CREATE TABLE IF NOT EXISTS posts (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                consultant_id INTEGER NOT NULL,
                body TEXT NOT NULL,
                image_url TEXT, image_w INTEGER, image_h INTEGER,
                share_count INTEGER NOT NULL DEFAULT 0,
                created_at TEXT NOT NULL,
                deleted_at TEXT, deleted_by TEXT)");
            $conn->exec("CREATE INDEX IF NOT EXISTS idx_posts_consultant ON posts (consultant_id, id)");
            $conn->exec("CREATE TABLE IF NOT EXISTS post_likes (
                post_id INTEGER NOT NULL, user_id INTEGER NOT NULL, created_at TEXT NOT NULL,
                PRIMARY KEY (post_id, user_id))");
            $conn->exec("CREATE TABLE IF NOT EXISTS post_comments (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                post_id INTEGER NOT NULL, user_id INTEGER NOT NULL,
                body TEXT NOT NULL, created_at TEXT NOT NULL)");
            $conn->exec("CREATE INDEX IF NOT EXISTS idx_post_comments_post ON post_comments (post_id, id)");
        } else {
            $conn->exec("CREATE TABLE IF NOT EXISTS `posts` (
                `id` INT AUTO_INCREMENT PRIMARY KEY,
                `consultant_id` INT NOT NULL,
                `body` TEXT NOT NULL,
                `image_url` VARCHAR(500) NULL, `image_w` INT NULL, `image_h` INT NULL,
                `share_count` INT NOT NULL DEFAULT 0,
                `created_at` DATETIME NOT NULL,
                `deleted_at` DATETIME NULL, `deleted_by` VARCHAR(20) NULL,
                INDEX `idx_posts_consultant` (`consultant_id`, `id`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");
            $conn->exec("CREATE TABLE IF NOT EXISTS `post_likes` (
                `post_id` INT NOT NULL, `user_id` INT NOT NULL, `created_at` DATETIME NOT NULL,
                PRIMARY KEY (`post_id`, `user_id`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");
            $conn->exec("CREATE TABLE IF NOT EXISTS `post_comments` (
                `id` INT AUTO_INCREMENT PRIMARY KEY,
                `post_id` INT NOT NULL, `user_id` INT NOT NULL,
                `body` TEXT NOT NULL, `created_at` DATETIME NOT NULL,
                INDEX `idx_post_comments_post` (`post_id`, `id`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");
        }
        self::$migrated = true;
    }

    public static function nowUtc() {
        return gmdate('Y-m-d H:i:s');
    }

    public static function iso($dbTime) {
        return $dbTime ? str_replace(' ', 'T', substr($dbTime, 0, 19)) . 'Z' : null;
    }

    /** Role comes from the database, not the token, so a role change applies at once. */
    public static function userRow($conn, $userId) {
        $stmt = $conn->prepare("SELECT id, name, role, avatar, device_token FROM users WHERE id = :id LIMIT 1");
        $stmt->execute([':id' => $userId]);
        $user = $stmt->fetch();
        if (!$user) {
            ResponseHelper::error("Account not found.", 401);
        }
        return $user;
    }

    /**
     * Posts newest-first with author and counts, as seen by $viewerId.
     * $filters: before_id, consultant_id, post_id. Returns one more row than $limit when more exist.
     */
    public static function fetchPosts($conn, $viewerId, array $filters = [], $limit = self::PAGE_SIZE) {
        $where = ["p.deleted_at IS NULL"];
        $params = [':me' => $viewerId];
        if (!empty($filters['before_id'])) {
            $where[] = "p.id < :before";
            $params[':before'] = intval($filters['before_id']);
        }
        if (!empty($filters['consultant_id'])) {
            $where[] = "p.consultant_id = :cid";
            $params[':cid'] = intval($filters['consultant_id']);
        }
        if (!empty($filters['post_id'])) {
            $where[] = "p.id = :pid";
            $params[':pid'] = intval($filters['post_id']);
        }
        $take = intval($limit) + 1;

        $stmt = $conn->prepare("
            SELECT p.*, u.name AS author_name, u.avatar AS author_avatar, u.title AS author_title,
                   u.is_online AS author_is_online,
                   (SELECT COUNT(*) FROM post_likes l WHERE l.post_id = p.id) AS like_count,
                   (SELECT COUNT(*) FROM post_comments c WHERE c.post_id = p.id) AS comment_count,
                   (SELECT COUNT(*) FROM post_likes ml WHERE ml.post_id = p.id AND ml.user_id = :me) AS liked_by_me
            FROM posts p
            JOIN users u ON u.id = p.consultant_id
            WHERE " . implode(' AND ', $where) . "
            ORDER BY p.id DESC
            LIMIT $take");
        $stmt->execute($params);
        return $stmt->fetchAll();
    }

    /** Live post row, or sends 404 and exits. */
    public static function requirePost($conn, $postId) {
        $stmt = $conn->prepare("SELECT * FROM posts WHERE id = :id AND deleted_at IS NULL LIMIT 1");
        $stmt->execute([':id' => $postId]);
        $post = $stmt->fetch();
        if (!$post) {
            ResponseHelper::error("This thread is no longer available.", 404);
        }
        return $post;
    }

    public static function postToApi($row, $viewerId) {
        return [
            'id'            => intval($row['id']),
            'body'          => $row['body'],
            'image_url'     => $row['image_url'] ?: null,
            'image_w'       => empty($row['image_w']) ? null : intval($row['image_w']),
            'image_h'       => empty($row['image_h']) ? null : intval($row['image_h']),
            'author' => [
                'id'        => intval($row['consultant_id']),
                'name'      => $row['author_name'] ?? '',
                'avatar'    => $row['author_avatar'] ?? null,
                'title'     => $row['author_title'] ?? null,
                'is_online' => intval($row['author_is_online'] ?? 0),
            ],
            'like_count'    => intval($row['like_count'] ?? 0),
            'comment_count' => intval($row['comment_count'] ?? 0),
            'share_count'   => intval($row['share_count'] ?? 0),
            'liked_by_me'   => intval($row['liked_by_me'] ?? 0) > 0,
            'is_mine'       => intval($row['consultant_id']) === intval($viewerId),
            'created_at'    => self::iso($row['created_at']),
        ];
    }

    /** Expects user_name / user_avatar / user_role joined in. */
    public static function commentToApi($row, $viewerId, $postAuthorId) {
        $mine = intval($row['user_id']) === intval($viewerId);
        return [
            'id'         => intval($row['id']),
            'post_id'    => intval($row['post_id']),
            'body'       => $row['body'],
            'user' => [
                'id'     => intval($row['user_id']),
                'name'   => $row['user_name'] ?? '',
                'avatar' => $row['user_avatar'] ?? null,
                'role'   => $row['user_role'] ?? 'client',
            ],
            'is_author'  => intval($row['user_id']) === intval($postAuthorId),
            'can_delete' => $mine || intval($postAuthorId) === intval($viewerId),
            'created_at' => self::iso($row['created_at']),
        ];
    }

    public static function counts($conn, $postId) {
        $likes = $conn->prepare("SELECT COUNT(*) FROM post_likes WHERE post_id = :p");
        $likes->execute([':p' => $postId]);
        $comments = $conn->prepare("SELECT COUNT(*) FROM post_comments WHERE post_id = :p");
        $comments->execute([':p' => $postId]);
        return ['like_count' => intval($likes->fetchColumn()), 'comment_count' => intval($comments->fetchColumn())];
    }
}
