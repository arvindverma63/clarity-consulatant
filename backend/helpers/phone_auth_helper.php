<?php
/**
 * Phone OTP (Twilio Verify) + guest login helpers.
 *
 * Phone and guest users are stored in the existing `users` table using a
 * synthetic email (e.g. 919876543210@phone.clarity.app) so no schema change is needed.
 */

require_once __DIR__ . '/settings.php';
require_once __DIR__ . '/response.php';
require_once __DIR__ . '/auth_helper.php';

class PhoneAuthHelper {
    const PHONE_EMAIL_DOMAIN = 'phone.clarity.app';
    const GUEST_EMAIL_DOMAIN = 'guest.clarity.app';

    /** Normalise input to E.164. 10-digit numbers are treated as Indian (+91). */
    public static function normalizePhone($raw) {
        $digits = preg_replace('/\D+/', '', (string)$raw);
        if (strlen($digits) === 10) {
            $digits = '91' . $digits;
        }
        if (strlen($digits) < 11 || strlen($digits) > 15) {
            return null;
        }
        return '+' . $digits;
    }

    public static function phoneEmail($e164) {
        return ltrim($e164, '+') . '@' . self::PHONE_EMAIL_DOMAIN;
    }

    /** Adds users.phone (E.164, unique) if missing. Consultants are matched on this column. */
    public static function ensurePhoneColumn($conn) {
        try {
            $conn->query("SELECT phone FROM users LIMIT 1");
        } catch (PDOException $e) {
            $conn->exec("ALTER TABLE users ADD COLUMN phone VARCHAR(20) NULL");
            try {
                $conn->exec("CREATE UNIQUE INDEX uq_users_phone ON users (phone)");
            } catch (PDOException $e2) {
                // index may already exist
            }
        }
    }

    /** Consultant account linked to this E.164 number, or null. */
    public static function findConsultantByPhone($conn, $e164) {
        self::ensurePhoneColumn($conn);
        $stmt = $conn->prepare("SELECT id, role FROM users WHERE phone = :p AND role = 'consultant' LIMIT 1");
        $stmt->execute([':p' => $e164]);
        return $stmt->fetch() ?: null;
    }

    /** Calls a Twilio Verify endpoint. Returns [httpStatus, decodedBody]. */
    public static function twilioVerify($path, array $fields) {
        $sid     = AppSettings::get('twilio_account_sid');
        $token   = AppSettings::get('twilio_auth_token');
        $service = AppSettings::get('twilio_verify_service_sid');

        if (!$sid || !$token || !$service) {
            ResponseHelper::error("OTP service is not configured. Add Twilio credentials in Admin → OTP Settings.", 500);
        }

        $url = "https://verify.twilio.com/v2/Services/{$service}/{$path}";
        $ch = curl_init($url);
        curl_setopt_array($ch, [
            CURLOPT_POST           => true,
            CURLOPT_POSTFIELDS     => http_build_query($fields),
            CURLOPT_USERPWD        => "{$sid}:{$token}",
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_TIMEOUT        => 15,
        ]);
        $body = curl_exec($ch);
        $status = curl_getinfo($ch, CURLINFO_HTTP_CODE);
        $err = curl_error($ch);
        curl_close($ch);

        if ($body === false) {
            ResponseHelper::error("Could not reach OTP service: " . $err, 502);
        }
        return [$status, json_decode($body, true) ?: []];
    }

    /** Builds the standard {user, token} login response shape used by login.php. */
    public static function respondWithUser($conn, $userId, $message, $statusCode = 200) {
        $conn->prepare("UPDATE users SET is_online = 1 WHERE id = :id")->execute([':id' => $userId]);
        self::ensurePhoneColumn($conn);

        $stmt = $conn->prepare("
            SELECT id, name, email, phone, role, avatar, title, category, bio, hourly_rate, rating, reviews_count, is_online
            FROM users WHERE id = :id LIMIT 1
        ");
        $stmt->execute([':id' => $userId]);
        $user = $stmt->fetch();

        $user['id'] = intval($user['id']);
        $user['hourly_rate'] = floatval($user['hourly_rate']);
        $user['rating'] = floatval($user['rating']);
        $user['reviews_count'] = intval($user['reviews_count']);
        $user['is_online'] = 1;

        $token = AuthHelper::generateToken($user['id'], $user['email'], $user['role']);
        ResponseHelper::success($message, ['user' => $user, 'token' => $token], $statusCode);
    }

    /** Creates a client user with an unusable random password (login is OTP/guest only). */
    public static function createClient($conn, $name, $email, $title) {
        $stmt = $conn->prepare("
            INSERT INTO users (name, email, password_hash, role, title, category, hourly_rate, avatar, is_online)
            VALUES (:name, :email, :password_hash, 'client', :title, '', 0, NULL, 1)
        ");
        $stmt->execute([
            ':name'          => $name,
            ':email'         => $email,
            ':password_hash' => password_hash(bin2hex(random_bytes(32)), PASSWORD_BCRYPT),
            ':title'         => $title,
        ]);
        return intval($conn->lastInsertId());
    }
}
