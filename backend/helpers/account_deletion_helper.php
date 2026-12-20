<?php
/**
 * Account deletion.
 *
 * The users row is anonymised rather than removed so that payment, payout and call
 * records (kept for tax and dispute reasons) still point at a valid row, and the other
 * side of a chat sees "Deleted user". Personal content, uploads and identifiers are erased.
 */

class AccountDeletionBlocked extends Exception {}

class AccountDeletionHelper {
    const EMAIL_DOMAIN = 'deleted.invalid';
    const DELETED_NAME = 'Deleted user';

    public static function isDeletedEmail($email) {
        $suffix = '@' . self::EMAIL_DOMAIN;
        return is_string($email) && substr($email, -strlen($suffix)) === $suffix;
    }

    /** Throws AccountDeletionBlocked with a user-facing message when deletion must not proceed. */
    public static function deleteAccount($conn, $userId) {
        $user = $conn->prepare("SELECT * FROM users WHERE id = :id");
        $user->execute([':id' => $userId]);
        $user = $user->fetch();
        if (!$user || self::isDeletedEmail($user['email'] ?? '')) {
            return;
        }

        if (self::tableExists($conn, 'payout_requests')) {
            $p = $conn->prepare("SELECT COUNT(*) FROM payout_requests WHERE consultant_id = :id AND status = 'pending'");
            $p->execute([':id' => $userId]);
            if ((int)$p->fetchColumn() > 0) {
                throw new AccountDeletionBlocked('You have a payout request that is still being processed. Please wait until it is paid or rejected, then delete your account.');
            }
        }

        $files = [];
        $id = [':id' => $userId];
        $phone = $user['phone'] ?? null;

        if (!empty($user['avatar'])) {
            $files[] = self::avatarPath($user['avatar']);
        }

        // Call snapshots, except those tied to a report still under review.
        if (self::tableExists($conn, 'call_screenshots')) {
            $openRooms = self::tableExists($conn, 'moderation_reports')
                ? "AND room_id NOT IN (SELECT room_id FROM moderation_reports WHERE status = 'pending' AND room_id IS NOT NULL)"
                : '';
            $s = $conn->prepare("SELECT id, file_path FROM call_screenshots WHERE user_id = :id $openRooms");
            $s->execute($id);
            $shotIds = [];
            foreach ($s->fetchAll() as $row) {
                $shotIds[] = (int)$row['id'];
                $files[] = self::rootPath($row['file_path']);
            }
            if ($shotIds) {
                $conn->exec("DELETE FROM call_screenshots WHERE id IN (" . implode(',', $shotIds) . ")");
            }
        }

        // Expert applications (identity number and selfie).
        if (self::tableExists($conn, 'consultant_applications')) {
            $where = 'user_id = :id';
            $params = $id;
            if ($phone) {
                $where .= ' OR phone = :p OR phone = :p10';
                $params[':p'] = $phone;
                $params[':p10'] = substr(preg_replace('/\D/', '', $phone), -10);
            }
            $a = $conn->prepare("SELECT selfie_path FROM consultant_applications WHERE $where");
            $a->execute($params);
            foreach ($a->fetchAll() as $row) {
                if (!empty($row['selfie_path'])) $files[] = self::rootPath($row['selfie_path']);
            }
            $conn->prepare("DELETE FROM consultant_applications WHERE $where")->execute($params);
        }

        $conn->beginTransaction();
        try {
            $statements = [
                "DELETE FROM comment_likes WHERE user_id = :id",
                "DELETE FROM post_likes WHERE user_id = :id",
                "DELETE FROM post_likes WHERE post_id IN (SELECT id FROM posts WHERE consultant_id = :id)",
                "DELETE FROM post_comments WHERE user_id = :id",
                "DELETE FROM post_comments WHERE post_id IN (SELECT id FROM posts WHERE consultant_id = :id)",
                "DELETE FROM posts WHERE consultant_id = :id",
                "DELETE FROM follows WHERE follower_id = :id OR following_id = :id",
                "DELETE FROM notifications WHERE user_id = :id OR actor_id = :id",
                "DELETE FROM status_views WHERE viewer_id = :id OR status_id IN (SELECT id FROM statuses WHERE consultant_id = :id)",
                "DELETE FROM statuses WHERE consultant_id = :id",
                "DELETE FROM reviews WHERE client_id = :id OR consultant_id = :id",
                "DELETE FROM call_signals WHERE sender_id = :id OR receiver_id = :id",
                // Chats stay for the other person; blocking stops new messages and calls both ways.
                "UPDATE chat_conversations SET client_blocked = 1 WHERE client_id = :id",
                "UPDATE chat_conversations SET consultant_blocked = 1 WHERE consultant_id = :id",
            ];
            foreach ($statements as $sql) {
                self::run($conn, $sql, $id);
            }

            // Payout records are kept for accounts; only the last 4 characters of the destination remain.
            if (self::tableExists($conn, 'payout_requests')) {
                $rows = $conn->prepare("SELECT id, account_details FROM payout_requests WHERE consultant_id = :id");
                $rows->execute($id);
                $mask = $conn->prepare("UPDATE payout_requests SET account_details = :d WHERE id = :pid");
                foreach ($rows->fetchAll() as $row) {
                    $mask->execute([':d' => '****' . substr((string)$row['account_details'], -4), ':pid' => $row['id']]);
                }
            }

            $set = [
                'name = :name', 'email = :email', 'password_hash = :pw', "role = 'client'",
                'avatar = NULL', 'title = NULL', 'category = NULL', 'bio = NULL',
                'is_online = 0', 'device_token = NULL',
            ];
            foreach (['phone', 'google_email', 'languages'] as $col) {
                if (self::columnExists($conn, 'users', $col)) $set[] = "$col = NULL";
            }
            foreach (['available_minutes', 'wallet_balance'] as $col) {
                if (self::columnExists($conn, 'users', $col)) $set[] = "$col = 0";
            }
            $conn->prepare("UPDATE users SET " . implode(', ', $set) . " WHERE id = :id")->execute([
                ':name'  => self::DELETED_NAME,
                ':email' => 'deleted_' . $userId . '@' . self::EMAIL_DOMAIN,
                ':pw'    => password_hash(bin2hex(random_bytes(32)), PASSWORD_BCRYPT),
                ':id'    => $userId,
            ]);

            $conn->commit();
        } catch (Throwable $e) {
            $conn->rollBack();
            throw $e;
        }

        foreach (array_filter($files) as $path) {
            if (is_file($path)) @unlink($path);
        }
    }

    /** Runs a statement, skipping tables or columns this installation never created. */
    private static function run($conn, $sql, $params) {
        try {
            $conn->prepare($sql)->execute($params);
        } catch (PDOException $e) {
            $missing = in_array($e->getCode(), ['42S02', '42S22', 'HY000'], true)
                && preg_match('/no such (table|column)|doesn\'t exist|Unknown column/i', $e->getMessage());
            if (!$missing) throw $e;
        }
    }

    private static function tableExists($conn, $table) {
        try {
            $conn->query("SELECT 1 FROM $table LIMIT 1");
            return true;
        } catch (PDOException $e) {
            return false;
        }
    }

    private static function columnExists($conn, $table, $column) {
        try {
            $conn->query("SELECT $column FROM $table LIMIT 1");
            return true;
        } catch (PDOException $e) {
            return false;
        }
    }

    /** Paths like "uploads/..." stored relative to the folder that contains backend/. */
    private static function rootPath($relative) {
        $relative = ltrim(str_replace('\\', '/', (string)$relative), '/');
        if (strpos($relative, 'uploads/') !== 0 || strpos($relative, '..') !== false) return null;
        return __DIR__ . '/../../' . $relative;
    }

    /** Avatars are stored as full URLs; only files in backend/uploads/avatars are ours to delete. */
    private static function avatarPath($url) {
        if (!preg_match('#/uploads/avatars/([A-Za-z0-9_.-]+)$#', (string)$url, $m)) return null;
        return __DIR__ . '/../uploads/avatars/' . $m[1];
    }
}
