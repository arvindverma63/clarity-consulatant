<?php
/**
 * Client <-> consultant chat, stored in our own database (no Firebase storage).
 * Times are stored and returned in UTC ("2026-11-07T10:15:00Z").
 */

require_once __DIR__ . '/response.php';

class ChatHelper {
    const MAX_LENGTH = 2000;

    public static function ensureSchema($conn, $driver) {
        if ($driver === 'sqlite') {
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
            return;
        }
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

    /** API shape for a conversation, from the point of view of $userId. Expects peer_* columns joined in. */
    public static function conversationToApi($row, $userId) {
        $isClient = intval($row['client_id']) === intval($userId);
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
        return [
            'id'              => intval($m['id']),
            'conversation_id' => intval($m['conversation_id']),
            'sender_id'       => intval($m['sender_id']),
            'body'            => $m['body'],
            'created_at'      => self::iso($m['created_at']),
        ];
    }
}
