<?php
/**
 * Trust & Safety: Moderation Helper.
 * Handles adult content, profanity/abuse detection, violation logging, and evidence screenshots.
 */

require_once __DIR__ . '/settings.php';
require_once __DIR__ . '/image_host.php';

class ModerationHelper {
    private static $migrated = false;

    // Comprehensive abusive / vulgar / profanity keywords (English + Hindi / Hinglish)
    private static $abusiveWords = [
        // English profanities
        'fuck', 'fucking', 'fucker', 'motherfucker', 'bitch', 'bitches', 'bastard', 'asshole',
        'cunt', 'dickhead', 'dipshit', 'twat', 'slut', 'whore', 'bullshit', 'piss off',
        // Hindi / Hinglish abusive slang
        'chutiya', 'chutiye', 'chutya', 'bhenchod', 'behenchod', 'behnchod', 'mc', 'bc',
        'madarchod', 'maderchod', 'madarjaat', 'gaand', 'gand', 'gandu', 'randi', 'rndi',
        'bsdk', 'bhosdike', 'bhosadike', 'bhosdi', 'harami', 'haramkhor', 'lavde', 'laude',
        'lawda', 'lodu', 'chut', 'choot', 'chinal', 'saala', 'saale', 'kamina', 'kutta',
        'tatty', 'chodu', 'jhantu', 'jhatu', 'jhaatu', 'bhadva', 'bhadwe', 'hijra', 'chakka'
    ];

    // Comprehensive adult / sexually explicit / NSFW keywords (English + Hindi / Hinglish)
    private static $adultWords = [
        // English adult / explicit terms
        'porn', 'porno', 'xxx', 'pornography', 'nude', 'nudes', 'send nudes', 'naked',
        'sex video', 'sex chat', 'boobs', 'boobies', 'vagina', 'penis', 'cock', 'pussy',
        'masturbat', 'masturbation', 'strip show', 'striptease', 'blowjob', 'handjob',
        'horny', 'hardcore', 'erotic', 'webcam show', 'cam girl', 'call girl',
        // Hindi / Hinglish adult terms
        'muth', 'mutth', 'boob', 'chuchi', 'chuchiya', 'lund', 'land', 'ling', 'yoni',
        'sambhog', 'chudai', 'chodna', 'choda', 'pelna', 'suhagrat'
    ];

    /** Ensures moderation_reports table exists and migrations applied */
    public static function ensureSchema($conn, $driver) {
        if (self::$migrated) return;
        $mysql = $driver !== 'sqlite';

        if (!$mysql) {
            $conn->exec("CREATE TABLE IF NOT EXISTS moderation_reports (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                reporter_id INTEGER NOT NULL DEFAULT 0,
                offender_id INTEGER NOT NULL,
                type TEXT NOT NULL,
                reason TEXT NOT NULL,
                content_snippet TEXT,
                screenshot_url TEXT,
                room_id TEXT,
                status TEXT NOT NULL DEFAULT 'pending',
                admin_notes TEXT,
                created_at DATETIME DEFAULT CURRENT_TIMESTAMP
            )");
            @$conn->exec("ALTER TABLE call_sessions ADD COLUMN has_violation INTEGER DEFAULT 0");
        } else {
            $conn->exec("CREATE TABLE IF NOT EXISTS `moderation_reports` (
                `id` INT AUTO_INCREMENT PRIMARY KEY,
                `reporter_id` INT NOT NULL DEFAULT 0,
                `offender_id` INT NOT NULL,
                `type` ENUM('chat_text', 'chat_image', 'video_call') NOT NULL,
                `reason` VARCHAR(150) NOT NULL,
                `content_snippet` TEXT NULL,
                `screenshot_url` VARCHAR(500) NULL,
                `room_id` VARCHAR(100) NULL,
                `status` ENUM('pending', 'warned', 'banned', 'dismissed') NOT NULL DEFAULT 'pending',
                `admin_notes` TEXT NULL,
                `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                INDEX `idx_offender` (`offender_id`),
                INDEX `idx_status` (`status`),
                INDEX `idx_room` (`room_id`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");

            try {
                @$conn->exec("ALTER TABLE `call_sessions` ADD COLUMN `has_violation` TINYINT(1) NOT NULL DEFAULT 0");
            } catch (Exception $e) {}
        }

        // Create violations upload folder if local
        $uploadDir = __DIR__ . '/../uploads/violations';
        if (!is_dir($uploadDir)) {
            @mkdir($uploadDir, 0755, true);
        }

        self::$migrated = true;
    }

    /**
     * Normalizes text (removes leetspeak, punctuation, spacing) and checks for abusive/adult content.
     * Returns: ['is_violation' => bool, 'category' => 'adult'|'abusive'|null, 'match' => string|null, 'reason' => string|null]
     */
    public static function checkText($text) {
        if (!is_string($text) || trim($text) === '') {
            return ['is_violation' => false, 'category' => null, 'match' => null, 'reason' => null];
        }

        $raw = mb_strtolower(trim($text), 'UTF-8');

        // 1. Leetspeak mapping
        $leetspeak = [
            '@' => 'a', '4' => 'a', '8' => 'b', '3' => 'e', '1' => 'i', '!' => 'i',
            '0' => 'o', '$' => 's', '5' => 's', '7' => 't', '+' => 't', '9' => 'g'
        ];
        $normalized = strtr($raw, $leetspeak);

        // Remove punctuation and extra whitespace
        $cleaned = preg_replace('/[^\p{L}\p{N}\s]/u', ' ', $normalized);
        $cleaned = preg_replace('/\s+/', ' ', $cleaned);

        // Collapsed (for spaced out words like "s e x" or "f u c k")
        $collapsed = preg_replace('/\s+/', '', $cleaned);

        // Check for Adult Content first (higher severity)
        foreach (self::$adultWords as $word) {
            $pattern = '/\b' . preg_quote($word, '/') . '\b/i';
            if (preg_match($pattern, $cleaned) || (strlen($word) >= 4 && strpos($collapsed, $word) !== false)) {
                return [
                    'is_violation' => true,
                    'category'     => 'adult',
                    'match'        => $word,
                    'reason'       => 'Sexually explicit or adult content is strictly prohibited.'
                ];
            }
        }

        // Check for Abusive / Profanity words
        foreach (self::$abusiveWords as $word) {
            $pattern = '/\b' . preg_quote($word, '/') . '\b/i';
            if (preg_match($pattern, $cleaned) || (strlen($word) >= 4 && strpos($collapsed, $word) !== false)) {
                return [
                    'is_violation' => true,
                    'category'     => 'abusive',
                    'match'        => $word,
                    'reason'       => 'Abusive or harassing language is strictly prohibited.'
                ];
            }
        }

        return ['is_violation' => false, 'category' => null, 'match' => null, 'reason' => null];
    }

    /**
     * Saves screenshot from base64 string or binary.
     * Uses ImgBB if configured, otherwise saves to backend/uploads/violations/
     */
    public static function saveScreenshot($base64Data, $prefix = 'violation') {
        if (empty($base64Data)) return null;

        // Try ImgBB first if API key configured
        if (!empty(AppSettings::get('imgbb_api_key'))) {
            $res = ImageHost::uploadBase64($base64Data);
            if (!empty($res['url'])) {
                return $res['url'];
            }
        }

        // Fallback: save to backend/uploads/violations/
        $clean = preg_replace('#^data:image/[^;]+;base64,#', '', $base64Data);
        $bin = base64_decode($clean, true);
        if (!$bin) return null;

        $dir = __DIR__ . '/../uploads/violations';
        if (!is_dir($dir)) {
            @mkdir($dir, 0755, true);
        }

        $filename = $prefix . '_' . time() . '_' . substr(bin2hex(random_bytes(6)), 0, 8) . '.jpg';
        $filepath = $dir . '/' . $filename;
        if (file_put_contents($filepath, $bin) !== false) {
            // Determine public URL
            $isHttps = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') || (isset($_SERVER['SERVER_PORT']) && $_SERVER['SERVER_PORT'] == 443);
            $host = $_SERVER['HTTP_HOST'] ?? 'localhost';
            $protocol = $isHttps ? 'https://' : 'http://';

            // Check if backend directory is part of URI path
            $reqUri = $_SERVER['REQUEST_URI'] ?? '';
            $basePath = (strpos($reqUri, '/backend/') !== false) ? '/backend/uploads/violations/' : '/uploads/violations/';
            return $protocol . $host . $basePath . $filename;
        }

        return null;
    }

    /** Records a violation into moderation_reports */
    public static function logReport($conn, array $data) {
        $reporterId = intval($data['reporter_id'] ?? 0);
        $offenderId = intval($data['offender_id'] ?? 0);
        $type       = in_array($data['type'] ?? '', ['chat_text', 'chat_image', 'video_call']) ? $data['type'] : 'video_call';
        $reason     = mb_substr(trim((string)($data['reason'] ?? 'Inappropriate content')), 0, 150);
        $snippet    = !empty($data['content_snippet']) ? (string)$data['content_snippet'] : null;
        $screenshot = !empty($data['screenshot_url']) ? (string)$data['screenshot_url'] : null;
        $roomId     = !empty($data['room_id']) ? (string)$data['room_id'] : null;

        $stmt = $conn->prepare("
            INSERT INTO moderation_reports (reporter_id, offender_id, type, reason, content_snippet, screenshot_url, room_id, status)
            VALUES (:r, :o, :t, :re, :s, :sc, :rm, 'pending')
        ");
        $stmt->execute([
            ':r'  => $reporterId,
            ':o'  => $offenderId,
            ':t'  => $type,
            ':re' => $reason,
            ':s'  => $snippet,
            ':sc' => $screenshot,
            ':rm' => $roomId,
        ]);

        $reportId = intval($conn->lastInsertId());

        // Mark call session if video call
        if ($roomId) {
            try {
                $conn->prepare("UPDATE call_sessions SET has_violation = 1 WHERE room_id = :rm")->execute([':rm' => $roomId]);
            } catch (Exception $e) {}
        }

        return $reportId;
    }
}

