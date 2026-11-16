<?php
/**
 * Client <-> consultant chat, stored in our own database (no Firebase storage).
 * Times are stored and returned in UTC ("2026-11-07T10:15:00Z").
 *
 * Features: text + image messages, delete for me, delete for everyone (sender only,
 * within DELETE_WINDOW like WhatsApp), and blocking (per side).
 */

require_once __DIR__ . '/response.php';

class ChatHelper {
    const MAX_LENGTH = 2000;
    /** "Delete for everyone" is allowed this long after sending (WhatsApp allows ~2.5 days). */
    const DELETE_WINDOW = 60 * 60 * 60;
    const DELETED_TEXT = 'This message was deleted';

    private static $migrated = false;

    public static function ensureSchema($conn, $driver) {
        if (self::$migrated) return;
        $mysql = $driver !== 'sqlite';

        if (!$mysql) {
            $conn->exec("CREATE TABLE IF NOT EXISTS chat_conversations (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                client_id INTEGER NOT NULL, consultant_id INTEGER NOT NULL,
                last_message TEXT, last_sender_id INTEGER, last_message_at TEXT,
                client_unread INTEGER NOT NULL DEFAULT 0, consultant_unread INTEGER NOT NULL DEFAULT 0,
                created_at TEXT NOT NULL,
                UNIQUE (client_id, consultant_id))");
            $conn->exec("CREATE TABLE IF NOT EXISTS chat_messages (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                conversation_id INTEGER NOT NULL, sender_id INTEGER NOT NULL,
                body TEXT NOT NULL, created_at TEXT NOT NULL)");
            $conn->exec("CREATE INDEX IF NOT EXISTS idx_chat_msg_conv ON chat_messages (conversation_id, id)");
        } else {
            $conn->exec("CREATE TABLE IF NOT EXISTS `chat_conversations` (
                `id` INT AUTO_INCREMENT PRIMARY KEY,
                `client_id` INT NOT NULL, `consultant_id` INT NOT NULL,
                `last_message` TEXT NULL, `last_sender_id` INT NULL, `last_message_at` DATETIME NULL,
                `client_unread` INT NOT NULL DEFAULT 0, `consultant_unread` INT NOT NULL DEFAULT 0,
                `created_at` DATETIME NOT NULL,
                UNIQUE KEY `uq_chat_pair` (`client_id`, `consultant_id`),
                INDEX `idx_chat_consultant` (`consultant_id`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");
            $conn->exec("CREATE TABLE IF NOT EXISTS `chat_messages` (
                `id` INT AUTO_INCREMENT PRIMARY KEY,
                `conversation_id` INT NOT NULL, `sender_id` INT NOT NULL,
                `body` TEXT NOT NULL, `created_at` DATETIME NOT NULL,
                INDEX `idx_chat_msg_conv` (`conversation_id`, `id`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");
        }

        // Columns added after the first release.
        self::addColumn($conn, 'chat_conversations', 'client_blocked', $mysql ? 'TINYINT(1) NOT NULL DEFAULT 0' : 'INTEGER NOT NULL DEFAULT 0');
        self::addColumn($conn, 'chat_conversations', 'consultant_blocked', $mysql ? 'TINYINT(1) NOT NULL DEFAULT 0' : 'INTEGER NOT NULL DEFAULT 0');
        self::addColumn($conn, 'chat_conversations', 'request_status', $mysql ? "VARCHAR(20) NOT NULL DEFAULT 'accepted'" : "TEXT NOT NULL DEFAULT 'accepted'");
        self::addColumn($conn, 'chat_conversations', 'requested_by', $mysql ? 'INT NULL' : 'INTEGER');
        self::addColumn($conn, 'chat_conversations', 'requested_at', $mysql ? 'DATETIME NULL' : 'TEXT');
        self::addColumn($conn, 'chat_conversations', 'responded_at', $mysql ? 'DATETIME NULL' : 'TEXT');
        self::addColumn($conn, 'chat_messages', 'image_url', $mysql ? 'VARCHAR(500) NULL' : 'TEXT');
        self::addColumn($conn, 'chat_messages', 'image_w', $mysql ? 'INT NULL' : 'INTEGER');
        self::addColumn($conn, 'chat_messages', 'image_h', $mysql ? 'INT NULL' : 'INTEGER');
        self::addColumn($conn, 'chat_messages', 'deleted_at', $mysql ? 'DATETIME NULL' : 'TEXT');
        self::addColumn($conn, 'chat_messages', 'hidden_client', $mysql ? 'TINYINT(1) NOT NULL DEFAULT 0' : 'INTEGER NOT NULL DEFAULT 0');
        self::addColumn($conn, 'chat_messages', 'hidden_consultant', $mysql ? 'TINYINT(1) NOT NULL DEFAULT 0' : 'INTEGER NOT NULL DEFAULT 0');
        try {
            $conn->exec("UPDATE chat_conversations SET request_status = 'none' WHERE last_message IS NULL AND request_status = 'accepted'");
        } catch (Exception $e) {}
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

    /** Conversation row if $userId takes part in it, otherwise sends 404 and exits. */
    public static function requireMembership($conn, $conversationId, $userId) {
        $stmt = $conn->prepare("SELECT * FROM chat_conversations WHERE id = :id AND (client_id = :u1 OR consultant_id = :u2) LIMIT 1");
        $stmt->execute([':id' => $conversationId, ':u1' => $userId, ':u2' => $userId]);
        $conv = $stmt->fetch();
        if (!$conv) {
            ResponseHelper::error("Conversation not found.", 404);
        }
        return $conv;
    }

    public static function isClient($conv, $userId) {
        return intval($conv['client_id']) === intval($userId);
    }

    /** @return array{blocked_by_me: bool, blocked_by_peer: bool} */
    public static function blockState($conv, $userId) {
        $mine = self::isClient($conv, $userId) ? 'client_blocked' : 'consultant_blocked';
        $peer = $mine === 'client_blocked' ? 'consultant_blocked' : 'client_blocked';
        return [
            'blocked_by_me'   => intval($conv[$mine] ?? 0) === 1,
            'blocked_by_peer' => intval($conv[$peer] ?? 0) === 1,
        ];
    }

    /** True if either side has blocked the other (used for chat and calls). */
    public static function isBlockedBetween($conn, $userA, $userB) {
        try {
            $stmt = $conn->prepare("SELECT client_blocked, consultant_blocked FROM chat_conversations
                WHERE (client_id = :a1 AND consultant_id = :b1) OR (client_id = :b2 AND consultant_id = :a2) LIMIT 1");
            $stmt->execute([':a1' => $userA, ':b1' => $userB, ':b2' => $userB, ':a2' => $userA]);
            $row = $stmt->fetch();
            return $row && (intval($row['client_blocked']) === 1 || intval($row['consultant_blocked']) === 1);
        } catch (PDOException $e) {
            return false; // chat tables not created yet
        }
    }

    /** Text shown in the conversation list for a message. */
    public static function preview($body, $hasImage) {
        $body = trim((string)$body);
        if ($hasImage) return $body !== '' ? 'Photo: ' . mb_substr($body, 0, 180) : 'Photo';
        return mb_substr($body, 0, 200);
    }

    /** API shape for a conversation, from the point of view of $userId. Expects peer_* columns joined in. */
    public static function conversationToApi($row, $userId) {
        $isClient = self::isClient($row, $userId);
        $block = self::blockState($row, $userId);
        $reqStatus = $row['request_status'] ?? 'accepted';
        $reqBy = $row['requested_by'] !== null ? intval($row['requested_by']) : null;
        $isRequester = $reqBy !== null && $reqBy === intval($userId);

        return [
            'id'              => intval($row['id']),
            'peer' => [
                'id'        => intval($isClient ? $row['consultant_id'] : $row['client_id']),
                'name'      => $row['peer_name'] ?? '',
                'avatar'    => $row['peer_avatar'] ?? null,
                'title'     => $row['peer_title'] ?? null,
                'role'      => $row['peer_role'] ?? ($isClient ? 'consultant' : 'client'),
                'is_online' => intval($row['peer_is_online'] ?? 0),
            ],
            'last_message'    => $row['last_message'],
            'last_sender_id'  => $row['last_sender_id'] !== null ? intval($row['last_sender_id']) : null,
            'last_message_at' => self::iso($row['last_message_at']),
            'unread'          => intval($isClient ? $row['client_unread'] : $row['consultant_unread']),
            'blocked_by_me'   => $block['blocked_by_me'],
            'request_status'  => $reqStatus,
            'requested_by'    => $reqBy,
            'is_requester'    => $isRequester,
        ];
    }

    /** SELECT that joins the "other person" for the user bound to :me (each placeholder used once). */
    public static function conversationSelect() {
        return "SELECT c.*, p.name AS peer_name, p.avatar AS peer_avatar, p.title AS peer_title,
                       p.role AS peer_role, p.is_online AS peer_is_online
                FROM chat_conversations c
                JOIN users p ON p.id = CASE WHEN c.client_id = :me THEN c.consultant_id ELSE c.client_id END";
    }

    public static function messageToApi($m) {
        $deleted = !empty($m['deleted_at']);
        return [
            'id'              => intval($m['id']),
            'conversation_id' => intval($m['conversation_id']),
            'sender_id'       => intval($m['sender_id']),
            'body'            => $deleted ? '' : $m['body'],
            'image_url'       => $deleted ? null : ($m['image_url'] ?? null),
            'image_w'         => $deleted || empty($m['image_w']) ? null : intval($m['image_w']),
            'image_h'         => $deleted || empty($m['image_h']) ? null : intval($m['image_h']),
            'deleted'         => $deleted,
            'created_at'      => self::iso($m['created_at']),
        ];
    }

    /** After a delete, refresh the conversation's last-message preview. */
    public static function refreshPreview($conn, $conversationId) {
        $stmt = $conn->prepare("SELECT * FROM chat_messages WHERE conversation_id = :c ORDER BY id DESC LIMIT 1");
        $stmt->execute([':c' => $conversationId]);
        $last = $stmt->fetch();
        if (!$last) return;
        $text = !empty($last['deleted_at']) ? self::DELETED_TEXT : self::preview($last['body'], !empty($last['image_url']));
        $conn->prepare("UPDATE chat_conversations SET last_message = :t, last_sender_id = :s WHERE id = :c")
             ->execute([':t' => $text, ':s' => $last['sender_id'], ':c' => $conversationId]);
    }
}
