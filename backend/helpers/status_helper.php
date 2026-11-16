<?php
/**
 * WhatsApp-style Status Helper
 * Handles 24-hour expiring statuses for consultants and view tracking.
 */

require_once __DIR__ . '/response.php';
require_once __DIR__ . '/image_host.php';

class StatusHelper {
    private static $migrated = false;

    public static function nowUtc() {
        return gmdate('Y-m-d H:i:s');
    }

    public static function iso($dbTime) {
        return $dbTime ? str_replace(' ', 'T', substr($dbTime, 0, 19)) . 'Z' : null;
    }

    public static function timeAgo($dbTime) {
        if (!$dbTime) return '';
        $timestamp = strtotime($dbTime . ' UTC');
        $diff = time() - $timestamp;
        if ($diff < 60) return 'Just now';
        if ($diff < 3600) return floor($diff / 60) . 'm ago';
        if ($diff < 86400) return floor($diff / 3600) . 'h ago';
        return 'Yesterday';
    }

    public static function ensureSchema($conn, $driver) {
        if (self::$migrated) return;
        $mysql = $driver !== 'sqlite';

        if (!$mysql) {
            $conn->exec("CREATE TABLE IF NOT EXISTS statuses (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                consultant_id INTEGER NOT NULL,
                media_type TEXT NOT NULL DEFAULT 'image',
                media_url TEXT,
                caption TEXT,
                bg_color TEXT DEFAULT '#075E54',
                font_style TEXT DEFAULT 'default',
                views_count INTEGER NOT NULL DEFAULT 0,
                created_at TEXT NOT NULL,
                expires_at TEXT NOT NULL,
                deleted_at TEXT
            )");
            $conn->exec("CREATE INDEX IF NOT EXISTS idx_statuses_consultant ON statuses (consultant_id, expires_at)");
            $conn->exec("CREATE INDEX IF NOT EXISTS idx_statuses_active ON statuses (expires_at, deleted_at)");

            $conn->exec("CREATE TABLE IF NOT EXISTS status_views (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                status_id INTEGER NOT NULL,
                viewer_id INTEGER NOT NULL,
                viewed_at TEXT NOT NULL,
                UNIQUE (status_id, viewer_id)
            )");
            $conn->exec("CREATE INDEX IF NOT EXISTS idx_status_views_status ON status_views (status_id)");
        } else {
            $conn->exec("CREATE TABLE IF NOT EXISTS `statuses` (
                `id` INT AUTO_INCREMENT PRIMARY KEY,
                `consultant_id` INT NOT NULL,
                `media_type` VARCHAR(20) NOT NULL DEFAULT 'image',
                `media_url` VARCHAR(500) NULL,
                `caption` TEXT NULL,
                `bg_color` VARCHAR(20) NULL DEFAULT '#075E54',
                `font_style` VARCHAR(50) NULL DEFAULT 'default',
                `views_count` INT NOT NULL DEFAULT 0,
                `created_at` DATETIME NOT NULL,
                `expires_at` DATETIME NOT NULL,
                `deleted_at` DATETIME NULL,
                INDEX `idx_statuses_consultant` (`consultant_id`, `expires_at`),
                INDEX `idx_statuses_active` (`expires_at`, `deleted_at`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");

            $conn->exec("CREATE TABLE IF NOT EXISTS `status_views` (
                `id` INT AUTO_INCREMENT PRIMARY KEY,
                `status_id` INT NOT NULL,
                `viewer_id` INT NOT NULL,
                `viewed_at` DATETIME NOT NULL,
                UNIQUE KEY `uk_status_viewer` (`status_id`, `viewer_id`),
                INDEX `idx_status_views_status` (`status_id`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");
        }

        self::$migrated = true;
    }

    /**
     * Get user row by ID
     */
    public static function getUser($conn, $userId) {
        $stmt = $conn->prepare("SELECT id, name, email, role, avatar, title, is_online FROM users WHERE id = :id LIMIT 1");
        $stmt->execute([':id' => $userId]);
        return $stmt->fetch(PDO::FETCH_ASSOC);
    }

    /**
     * Format a single status item for the API
     */
    public static function formatStatusItem($row, $viewerId = null) {
        $hasViewed = false;
        if (!empty($row['has_viewed'])) {
            $hasViewed = (int)$row['has_viewed'] > 0;
        }

        return [
            'id' => (int)$row['id'],
            'consultant_id' => (int)$row['consultant_id'],
            'media_type' => $row['media_type'] ?? 'image',
            'media_url' => $row['media_url'] ?? null,
            'caption' => $row['caption'] ?? '',
            'bg_color' => $row['bg_color'] ?? '#075E54',
            'font_style' => $row['font_style'] ?? 'default',
            'views_count' => (int)($row['views_count'] ?? 0),
            'has_viewed' => $hasViewed,
            'created_at' => self::iso($row['created_at']),
            'expires_at' => self::iso($row['expires_at']),
            'time_ago' => self::timeAgo($row['created_at']),
            'is_mine' => $viewerId !== null && (int)$row['consultant_id'] === (int)$viewerId,
        ];
    }
}

