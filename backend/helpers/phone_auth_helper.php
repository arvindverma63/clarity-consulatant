<?php
/**
 * Phone OTP (MSG91, with Twilio Verify as a fallback) + guest login helpers.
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

    // -----------------------------------------------------------------------
    // OTP providers: MSG91 when its keys are saved in Admin -> API keys, otherwise Twilio.
    // -----------------------------------------------------------------------

    const OTP_LENGTH = 6;
    const OTP_EXPIRY_MINUTES = 10;

    /** 'msg91', 'twilio', or null when neither is configured. */
    public static function otpProvider() {
        if (AppSettings::get('msg91_auth_key') && AppSettings::get('msg91_template_id')) return 'msg91';
        if (AppSettings::get('twilio_account_sid') && AppSettings::get('twilio_auth_token') && AppSettings::get('twilio_verify_service_sid')) return 'twilio';
        return null;
    }

    private static function requireProvider() {
        $provider = self::otpProvider();
        if (!$provider) {
            ResponseHelper::error("OTP service is not configured. Add MSG91 keys in Admin → API keys.", 500);
        }
        return $provider;
    }

    /** Sends a code by SMS. Returns null on success, or [message, httpStatus] on failure. */
    public static function sendOtp($e164) {
        if (self::requireProvider() === 'msg91') {
            list($status, $body) = self::msg91Request('POST', 'otp', [
                'template_id' => AppSettings::get('msg91_template_id'),
                'mobile'      => ltrim($e164, '+'),
                'otp_length'  => self::OTP_LENGTH,
                'otp_expiry'  => self::OTP_EXPIRY_MINUTES,
            ]);
            return self::interpretMsg91Send($status, $body);
        }

        list($status, $body) = self::twilioVerify('Verifications', ['To' => $e164, 'Channel' => 'sms']);
        if ($status >= 200 && $status < 300) return null;
        return ['Could not send OTP: ' . ($body['message'] ?? 'Failed to send OTP.'), $status === 429 ? 429 : 400];
    }

    /** Checks a code. Returns null when it is correct, or [message, httpStatus] otherwise. */
    public static function verifyOtp($e164, $code) {
        if (self::requireProvider() === 'msg91') {
            list($status, $body) = self::msg91Request('GET', 'otp/verify', [
                'mobile' => ltrim($e164, '+'),
                'otp'    => $code,
            ]);
            return self::interpretMsg91Verify($status, $body);
        }

        list($status, $body) = self::twilioVerify('VerificationCheck', ['To' => $e164, 'Code' => $code]);
        if ($status === 404) return ['OTP expired. Please request a new one.', 400];
        if ($status < 200 || $status >= 300 || ($body['status'] ?? '') !== 'approved') {
            return ['Incorrect OTP. Please try again.', 401];
        }
        return null;
    }

    /** MSG91 answers HTTP 200 for most errors, with {"type":"error","message":"..."}. */
    public static function interpretMsg91Send($status, $body) {
        if ($status >= 200 && $status < 300 && ($body['type'] ?? '') === 'success') return null;
        $msg = (string)($body['message'] ?? 'Failed to send OTP.');
        error_log("MSG91 send failed ($status): $msg");
        if ($status === 401 || stripos($msg, 'auth') !== false) {
            return ['OTP service rejected our credentials. Please try again later.', 502];
        }
        if ($status === 429 || stripos($msg, 'limit') !== false) {
            return ['Too many OTP requests. Please wait a few minutes and try again.', 429];
        }
        return ['Could not send OTP: ' . $msg, 400];
    }

    public static function interpretMsg91Verify($status, $body) {
        if ($status >= 200 && $status < 300 && ($body['type'] ?? '') === 'success') return null;
        $msg = strtolower((string)($body['message'] ?? ''));
        if (strpos($msg, 'expire') !== false || strpos($msg, 'already verified') !== false || strpos($msg, 'not found') !== false) {
            return ['OTP expired. Please request a new one.', 400];
        }
        if (strpos($msg, 'limit') !== false) {
            return ['Too many wrong attempts. Please request a new OTP.', 429];
        }
        if ($status === 401 || strpos($msg, 'auth') !== false) {
            error_log("MSG91 verify auth failure ($status): $msg");
            return ['OTP service rejected our credentials. Please try again later.', 502];
        }
        return ['Incorrect OTP. Please try again.', 401];
    }

    /** Calls the MSG91 OTP API (v5). Returns [httpStatus, decodedBody]. */
    private static function msg91Request($method, $path, array $query) {
        $url = 'https://control.msg91.com/api/v5/' . $path . '?' . http_build_query($query);
        $ch = curl_init($url);
        curl_setopt_array($ch, [
            CURLOPT_CUSTOMREQUEST  => $method,
            CURLOPT_HTTPHEADER     => ['authkey: ' . AppSettings::get('msg91_auth_key'), 'Accept: application/json', 'Content-Type: application/json'],
            CURLOPT_POSTFIELDS     => $method === 'POST' ? '{}' : null,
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

    /** Calls a Twilio Verify endpoint. Returns [httpStatus, decodedBody]. */
    private static function twilioVerify($path, array $fields) {
        $sid     = AppSettings::get('twilio_account_sid');
        $token   = AppSettings::get('twilio_auth_token');
        $service = AppSettings::get('twilio_verify_service_sid');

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
