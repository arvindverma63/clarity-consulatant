<?php
/**
 * Threads: public posts written by consultants. Any signed-in user can like, comment (with
 * replies and GIFs), share, and follow consultants. Activity is recorded in `notifications`
 * and pushed over FCM. Stored in our own database; times are UTC.
 */

require_once __DIR__ . '/response.php';
require_once __DIR__ . '/push_helper.php';

class PostsHelper {
    const MAX_LENGTH = 2000;
    const COMMENT_MAX_LENGTH = 500;
    const PAGE_SIZE = 20;
    /** Followers pushed per new thread; everyone still gets the in-app notification. */
    const MAX_FOLLOWER_PUSHES = 100;

    private static $migrated = false;

    public static function ensureSchema($conn, $driver) {
        if (self::$migrated) return;
        $mysql = $driver !== 'sqlite';

        if (!$mysql) {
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
            $conn->exec("CREATE TABLE IF NOT EXISTS follows (
                follower_id INTEGER NOT NULL, following_id INTEGER NOT NULL, created_at TEXT NOT NULL,
                PRIMARY KEY (follower_id, following_id))");
            $conn->exec("CREATE INDEX IF NOT EXISTS idx_follows_following ON follows (following_id)");
            $conn->exec("CREATE TABLE IF NOT EXISTS notifications (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER NOT NULL, actor_id INTEGER NOT NULL, type TEXT NOT NULL,
                post_id INTEGER, comment_id INTEGER, preview TEXT,
                created_at TEXT NOT NULL, read_at TEXT)");
            $conn->exec("CREATE INDEX IF NOT EXISTS idx_notifications_user ON notifications (user_id, id)");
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
            $conn->exec("CREATE TABLE IF NOT EXISTS `follows` (
                `follower_id` INT NOT NULL, `following_id` INT NOT NULL, `created_at` DATETIME NOT NULL,
                PRIMARY KEY (`follower_id`, `following_id`),
                INDEX `idx_follows_following` (`following_id`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");
            $conn->exec("CREATE TABLE IF NOT EXISTS `notifications` (
                `id` INT AUTO_INCREMENT PRIMARY KEY,
                `user_id` INT NOT NULL, `actor_id` INT NOT NULL, `type` VARCHAR(20) NOT NULL,
                `post_id` INT NULL, `comment_id` INT NULL, `preview` VARCHAR(255) NULL,
                `created_at` DATETIME NOT NULL, `read_at` DATETIME NULL,
                INDEX `idx_notifications_user` (`user_id`, `id`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");
        }

        // Columns added after the first release: replies and a GIF/photo on comments.
        self::addColumn($conn, 'post_comments', 'parent_id', $mysql ? 'INT NULL' : 'INTEGER');
        self::addColumn($conn, 'post_comments', 'image_url', $mysql ? 'VARCHAR(500) NULL' : 'TEXT');
        self::addColumn($conn, 'post_comments', 'image_w', $mysql ? 'INT NULL' : 'INTEGER');
        self::addColumn($conn, 'post_comments', 'image_h', $mysql ? 'INT NULL' : 'INTEGER');

        if ($mysql) {
            $conn->exec("CREATE TABLE IF NOT EXISTS `comment_likes` (
                `comment_id` INT NOT NULL, `user_id` INT NOT NULL, `created_at` DATETIME NOT NULL,
                PRIMARY KEY (`comment_id`, `user_id`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");
        } else {
            $conn->exec("CREATE TABLE IF NOT EXISTS comment_likes (
                comment_id INTEGER NOT NULL, user_id INTEGER NOT NULL, created_at TEXT NOT NULL,
                PRIMARY KEY (comment_id, user_id))");
        }
        self::$migrated = true;
    }

    private static function addColumn($conn, $table, $column, $definition) {
        try {
            $conn->query("SELECT $column FROM $table LIMIT 1");
        } catch (PDOException $e) {
            $conn->exec("ALTER TABLE $table ADD COLUMN $column $definition");
        }
    }

    public static function nowUtc() {
        return gmdate('Y-m-d H:i:s');
    }

    public static function iso($dbTime) {
        return $dbTime ? str_replace(' ', 'T', substr($dbTime, 0, 19)) . 'Z' : null;
    }

    public static function snippet($text, $max = 120) {
        $text = trim(preg_replace('/\s+/u', ' ', (string)$text));
        return mb_strlen($text) > $max ? mb_substr($text, 0, $max - 1) . '…' : $text;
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

    // -----------------------------------------------------------------------
    // Threads
    // -----------------------------------------------------------------------

    /** UTC start time for a period filter (day, week, month), or null for all time. */
    public static function periodStart($period, $now = null) {
        $seconds = ['day' => 86400, 'week' => 7 * 86400, 'month' => 30 * 86400][$period] ?? 0;
        return $seconds ? gmdate('Y-m-d H:i:s', ($now ?? time()) - $seconds) : null;
    }

    /**
     * Posts with author and counts, as seen by $viewerId.
     * $filters: before_id, consultant_id, post_id, q (text or author name), following (bool),
     *           sort ('latest' or 'top' = most reach), since (UTC datetime), offset (with sort=top).
     * Reach = likes + 2 x comments + 3 x shares.
     * Returns one more row than $limit when more exist.
     */
    public static function fetchPosts($conn, $viewerId, array $filters = [], $limit = self::PAGE_SIZE) {
        $where = ["p.deleted_at IS NULL"];
        $params = [':me' => $viewerId, ':me2' => $viewerId];
        $top = ($filters['sort'] ?? 'latest') === 'top';
        if (!empty($filters['since'])) {
            $where[] = "p.created_at >= :since";
            $params[':since'] = $filters['since'];
        }
        if (!$top && !empty($filters['before_id'])) {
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
        if (!empty($filters['following'])) {
            $where[] = "p.consultant_id IN (SELECT fo.following_id FROM follows fo WHERE fo.follower_id = :me3)";
            $params[':me3'] = $viewerId;
        }
        $q = trim((string)($filters['q'] ?? ''));
        if ($q !== '') {
            // '!' as the escape character works the same on MySQL and SQLite.
            $like = '%' . str_replace(['!', '%', '_'], ['!!', '!%', '!_'], $q) . '%';
            $where[] = "(p.body LIKE :q1 ESCAPE '!' OR u.name LIKE :q2 ESCAPE '!' OR u.title LIKE :q3 ESCAPE '!')";
            $params[':q1'] = $like;
            $params[':q2'] = $like;
            $params[':q3'] = $like;
        }
        $take = intval($limit) + 1;
        $order = $top ? "reach DESC, p.id DESC" : "p.id DESC";
        $offset = $top ? max(0, intval($filters['offset'] ?? 0)) : 0;

        $stmt = $conn->prepare("
            SELECT p.*, u.name AS author_name, u.avatar AS author_avatar, u.title AS author_title,
                   u.is_online AS author_is_online,
                   (SELECT COUNT(*) FROM post_likes l WHERE l.post_id = p.id) AS like_count,
                   (SELECT COUNT(*) FROM post_comments c WHERE c.post_id = p.id) AS comment_count,
                   (SELECT COUNT(*) FROM post_likes ml WHERE ml.post_id = p.id AND ml.user_id = :me) AS liked_by_me,
                   (SELECT COUNT(*) FROM follows f WHERE f.following_id = p.consultant_id AND f.follower_id = :me2) AS author_followed,
                   ((SELECT COUNT(*) FROM post_likes l2 WHERE l2.post_id = p.id)
                    + 2 * (SELECT COUNT(*) FROM post_comments c2 WHERE c2.post_id = p.id)
                    + 3 * p.share_count) AS reach
            FROM posts p
            JOIN users u ON u.id = p.consultant_id
            WHERE " . implode(' AND ', $where) . "
            ORDER BY $order
            LIMIT $take OFFSET $offset");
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
                'id'           => intval($row['consultant_id']),
                'name'         => $row['author_name'] ?? '',
                'avatar'       => $row['author_avatar'] ?? null,
                'title'        => $row['author_title'] ?? null,
                'is_online'    => intval($row['author_is_online'] ?? 0),
                'is_following' => intval($row['author_followed'] ?? 0) > 0,
            ],
            'like_count'    => intval($row['like_count'] ?? 0),
            'comment_count' => intval($row['comment_count'] ?? 0),
            'share_count'   => intval($row['share_count'] ?? 0),
            'liked_by_me'   => intval($row['liked_by_me'] ?? 0) > 0,
            'reach'         => intval($row['reach'] ?? 0),
            'is_mine'       => intval($row['consultant_id']) === intval($viewerId),
            'created_at'    => self::iso($row['created_at']),
        ];
    }

    public static function counts($conn, $postId) {
        $likes = $conn->prepare("SELECT COUNT(*) FROM post_likes WHERE post_id = :p");
        $likes->execute([':p' => $postId]);
        $comments = $conn->prepare("SELECT COUNT(*) FROM post_comments WHERE post_id = :p");
        $comments->execute([':p' => $postId]);
        return ['like_count' => intval($likes->fetchColumn()), 'comment_count' => intval($comments->fetchColumn())];
    }

    // -----------------------------------------------------------------------
    // Comments
    // -----------------------------------------------------------------------

    /** Comment rows with the writer and like counts; bind :cme to the viewer's id. */
    public static function commentSelect() {
        return "SELECT c.*, u.name AS user_name, u.avatar AS user_avatar, u.role AS user_role,
                       (SELECT COUNT(*) FROM comment_likes cl WHERE cl.comment_id = c.id) AS like_count,
                       (SELECT COUNT(*) FROM comment_likes ml WHERE ml.comment_id = c.id AND ml.user_id = :cme) AS liked_by_me
                FROM post_comments c JOIN users u ON u.id = c.user_id";
    }

    /** Deletes a comment, its replies, and their likes. */
    public static function deleteComment($conn, $commentId) {
        $conn->prepare("DELETE FROM comment_likes WHERE comment_id IN
                        (SELECT id FROM post_comments WHERE id = :id OR parent_id = :pid)")
             ->execute([':id' => $commentId, ':pid' => $commentId]);
        $conn->prepare("DELETE FROM post_comments WHERE id = :id OR parent_id = :pid")
             ->execute([':id' => $commentId, ':pid' => $commentId]);
    }

    /** Expects user_name / user_avatar / user_role joined in. Top-level comments get a `replies` list. */
    public static function commentToApi($row, $viewerId, $postAuthorId, $replies = null) {
        $mine = intval($row['user_id']) === intval($viewerId);
        $item = [
            'id'         => intval($row['id']),
            'post_id'    => intval($row['post_id']),
            'parent_id'  => empty($row['parent_id']) ? null : intval($row['parent_id']),
            'body'       => $row['body'],
            'image_url'  => !empty($row['image_url']) ? $row['image_url'] : null,
            'image_w'    => empty($row['image_w']) ? null : intval($row['image_w']),
            'image_h'    => empty($row['image_h']) ? null : intval($row['image_h']),
            'user' => [
                'id'     => intval($row['user_id']),
                'name'   => $row['user_name'] ?? '',
                'avatar' => $row['user_avatar'] ?? null,
                'role'   => $row['user_role'] ?? 'client',
            ],
            'is_author'  => intval($row['user_id']) === intval($postAuthorId),
            'can_delete' => $mine || intval($postAuthorId) === intval($viewerId),
            'like_count' => intval($row['like_count'] ?? 0),
            'liked_by_me' => intval($row['liked_by_me'] ?? 0) > 0,
            'created_at' => self::iso($row['created_at']),
        ];
        if (empty($row['parent_id'])) {
            $item['replies'] = $replies ?? [];
        }
        return $item;
    }

    /** Replies (oldest first) for the given top-level comment ids, grouped by parent id. */
    public static function repliesFor($conn, array $parentIds, $viewerId, $postAuthorId) {
        $grouped = [];
        $ids = implode(',', array_map('intval', $parentIds));
        if ($ids === '') return $grouped;
        $stmt = $conn->prepare(self::commentSelect() . " WHERE c.parent_id IN ($ids) ORDER BY c.id ASC");
        $stmt->execute([':cme' => $viewerId]);
        foreach ($stmt->fetchAll() as $row) {
            $grouped[intval($row['parent_id'])][] = self::commentToApi($row, $viewerId, $postAuthorId);
        }
        return $grouped;
    }

    /** Only GIFs served by Giphy's media hosts may be attached by URL. */
    public static function isGiphyUrl($url) {
        return is_string($url) && strlen($url) <= 500
            && preg_match('~^https://media[0-9]*\.giphy\.com/[A-Za-z0-9/_.\-?=&%]+$~', $url) === 1;
    }

    // -----------------------------------------------------------------------
    // People
    // -----------------------------------------------------------------------

    /** Row needs id, name, avatar, title, role and is_following. */
    public static function userToApi($row, $viewerId) {
        return [
            'id'           => intval($row['id']),
            'name'         => $row['name'] ?? '',
            'avatar'       => $row['avatar'] ?? null,
            'title'        => $row['title'] ?? null,
            'role'         => $row['role'] ?? 'client',
            'is_following' => intval($row['is_following'] ?? 0) > 0,
            'is_me'        => intval($row['id']) === intval($viewerId),
        ];
    }

    /** Column list for user lists; binds :me once. */
    public static function userColumns() {
        return "u.id, u.name, u.avatar, u.title, u.role,
                (SELECT COUNT(*) FROM follows mf WHERE mf.follower_id = :me AND mf.following_id = u.id) AS is_following";
    }

    public static function followCounts($conn, $userId) {
        $followers = $conn->prepare("SELECT COUNT(*) FROM follows WHERE following_id = :u");
        $followers->execute([':u' => $userId]);
        $following = $conn->prepare("SELECT COUNT(*) FROM follows WHERE follower_id = :u");
        $following->execute([':u' => $userId]);
        return ['follower_count' => intval($followers->fetchColumn()), 'following_count' => intval($following->fetchColumn())];
    }

    // -----------------------------------------------------------------------
    // Notifications
    // -----------------------------------------------------------------------

    /** What the notification says after the actor's name. */
    public static function notificationText($type) {
        $texts = [
            'like'     => 'liked your thread',
            'comment_like' => 'liked your comment',
            'comment'  => 'commented on your thread',
            'reply'    => 'replied to your comment',
            'follow'   => 'started following you',
            'new_post' => 'posted a new thread',
        ];
        return $texts[$type] ?? 'sent you an update';
    }

    /**
     * Records a notification for $recipientId and pushes it (best effort).
     * Likes (of threads and comments) and follows are recorded once per actor, so tapping on and off doesn't spam.
     * @param array $actor users row with id and name
     */
    public static function notify($conn, $recipientId, $actor, $type, $postId = null, $commentId = null, $preview = '') {
        $recipientId = intval($recipientId);
        $actorId = intval($actor['id']);
        if ($recipientId <= 0 || $recipientId === $actorId) return;

        try {
            if ($type === 'like') {
                $dup = $conn->prepare("SELECT 1 FROM notifications WHERE user_id = :u AND actor_id = :a AND type = 'like' AND post_id = :p LIMIT 1");
                $dup->execute([':u' => $recipientId, ':a' => $actorId, ':p' => $postId]);
                if ($dup->fetchColumn()) return;
            } elseif ($type === 'comment_like') {
                $dup = $conn->prepare("SELECT 1 FROM notifications WHERE user_id = :u AND actor_id = :a AND type = 'comment_like' AND comment_id = :c LIMIT 1");
                $dup->execute([':u' => $recipientId, ':a' => $actorId, ':c' => $commentId]);
                if ($dup->fetchColumn()) return;
            } elseif ($type === 'follow') {
                $dup = $conn->prepare("SELECT 1 FROM notifications WHERE user_id = :u AND actor_id = :a AND type = 'follow' LIMIT 1");
                $dup->execute([':u' => $recipientId, ':a' => $actorId]);
                if ($dup->fetchColumn()) return;
            }

            $preview = self::snippet($preview);
            $conn->prepare("INSERT INTO notifications (user_id, actor_id, type, post_id, comment_id, preview, created_at)
                            VALUES (:u, :a, :ty, :p, :c, :pv, :t)")
                 ->execute([
                     ':u' => $recipientId, ':a' => $actorId, ':ty' => $type, ':p' => $postId, ':c' => $commentId,
                     ':pv' => $preview !== '' ? $preview : null, ':t' => self::nowUtc(),
                 ]);

            $tok = $conn->prepare("SELECT device_token FROM users WHERE id = :id LIMIT 1");
            $tok->execute([':id' => $recipientId]);
            self::push($tok->fetchColumn(), $actor, $type, $postId, $preview);
        } catch (Throwable $e) {
            error_log('PostsHelper::notify failed: ' . $e->getMessage());
        }
    }

    private static function push($deviceToken, $actor, $type, $postId, $preview) {
        if (empty($deviceToken)) return;
        PushHelper::send(
            $deviceToken,
            trim(($actor['name'] ?? 'Someone') . ' ' . self::notificationText($type)),
            $preview !== '' ? $preview : 'Tap to open Ank Talks',
            ['type' => 'thread_activity', 'kind' => $type, 'post_id' => intval($postId), 'actor_id' => intval($actor['id'])],
            'clarity_messages'
        );
    }

    /** In-app notification for every follower of $actor about a new thread. */
    public static function notifyFollowersOfNewPost($conn, $actor, $postId, $preview) {
        try {
            $preview = self::snippet($preview);
            $conn->prepare("INSERT INTO notifications (user_id, actor_id, type, post_id, preview, created_at)
                            SELECT f.follower_id, :a, 'new_post', :p, :pv, :t FROM follows f WHERE f.following_id = :a2")
                 ->execute([
                     ':a' => intval($actor['id']), ':p' => $postId, ':pv' => $preview !== '' ? $preview : null,
                     ':t' => self::nowUtc(), ':a2' => intval($actor['id']),
                 ]);
        } catch (Throwable $e) {
            error_log('PostsHelper::notifyFollowersOfNewPost failed: ' . $e->getMessage());
        }
    }

    /** Pushes the new thread to followers. Slow (one request each): call after the response is sent. */
    public static function pushNewPostToFollowers($conn, $actor, $postId, $preview) {
        try {
            $limit = self::MAX_FOLLOWER_PUSHES;
            $stmt = $conn->prepare("SELECT u.device_token FROM follows f JOIN users u ON u.id = f.follower_id
                                    WHERE f.following_id = :a AND u.device_token IS NOT NULL AND u.device_token <> ''
                                    ORDER BY f.created_at DESC LIMIT $limit");
            $stmt->execute([':a' => intval($actor['id'])]);
            foreach ($stmt->fetchAll(PDO::FETCH_COLUMN) as $token) {
                self::push($token, $actor, 'new_post', $postId, self::snippet($preview));
            }
        } catch (Throwable $e) {
            error_log('PostsHelper::pushNewPostToFollowers failed: ' . $e->getMessage());
        }
    }
}
