<?php
/**
 * Sign-in for app store reviewers, who can't receive SMS codes.
 *
 * Admin → API keys holds two phone numbers (one per app) and a fixed code. For those numbers
 * no SMS is sent and the fixed code is accepted instead. The demo expert is hidden from
 * everyone except the reviewer's user account. Leave the code empty to turn this off.
 */

require_once __DIR__ . '/settings.php';
require_once __DIR__ . '/phone_auth_helper.php';
require_once __DIR__ . '/auth_helper.php';

class ReviewLoginHelper {
    const DEMO_EMAIL_DOMAIN = 'review.invalid';
    const MAX_FAILURES = 10;
    const CLIENT_MINUTES = 30;

    // Written to app_settings once, on first use, for the Google Play review. To turn the review
    // login off afterwards, clear the code in Admin → API keys; a saved empty value is never replaced.
    const DEFAULTS = [
        'review_client_phone' => '9000000001',
        'review_expert_phone' => '9000000002',
        'review_login_code'   => '102030',
    ];

    private static function ensureDefaults() {
        if (AppSettings::get('review_login_code', null) !== null) return;
        $conn = (new Database())->getConnection();
        if (!$conn) return;
        try {
            AppSettings::ensureTable($conn);
            foreach (self::DEFAULTS as $key => $value) {
                if (AppSettings::get($key, null) === null) AppSettings::set($conn, $key, $value);
            }
        } catch (PDOException $e) {
            error_log('Review login defaults not saved: ' . $e->getMessage());
        }
    }

    /** 'client' or 'expert' when $e164 is a reviewer number and the feature is on, else null. */
    public static function kindFor($e164) {
        self::ensureDefaults();
        if (!$e164 || trim((string)AppSettings::get('review_login_code', '')) === '') return null;
        if ($e164 === PhoneAuthHelper::normalizePhone(AppSettings::get('review_client_phone', ''))) return 'client';
        if ($e164 === PhoneAuthHelper::normalizePhone(AppSettings::get('review_expert_phone', ''))) return 'expert';
        return null;
    }

    /** Null when the code is right, else [message, httpStatus]. Locks after repeated wrong codes. */
    public static function checkCode($conn, $code) {
        $failures = intval(AppSettings::get('review_login_failures', '0'));
        if ($failures >= self::MAX_FAILURES) {
            return ['Too many wrong codes. Sign-in for this number is locked.', 429];
        }
        if (hash_equals(trim((string)AppSettings::get('review_login_code', '')), trim((string)$code))) {
            if ($failures > 0) AppSettings::set($conn, 'review_login_failures', '0');
            return null;
        }
        AppSettings::set($conn, 'review_login_failures', (string)($failures + 1));
        return ['Incorrect OTP. Please try again.', 401];
    }

    /** Makes sure the account for this reviewer number exists and is usable. */
    public static function prepareAccount($conn, $kind, $e164) {
        PhoneAuthHelper::ensurePhoneColumn($conn);

        if ($kind === 'client') {
            $email = PhoneAuthHelper::phoneEmail($e164);
            $stmt = $conn->prepare("SELECT id FROM users WHERE email = :e LIMIT 1");
            $stmt->execute([':e' => $email]);
            $id = $stmt->fetchColumn();
            if (!$id) {
                $id = PhoneAuthHelper::createClient($conn, 'Play reviewer', $email, 'Client');
            }
            // Calls need minutes; keep enough for a review without a real payment.
            $conn->prepare("UPDATE users SET phone = :p WHERE id = :id")->execute([':p' => $e164, ':id' => $id]);
            $conn->prepare("UPDATE users SET available_minutes = :m WHERE id = :id AND available_minutes < :m2")
                 ->execute([':m' => self::CLIENT_MINUTES, ':m2' => self::CLIENT_MINUTES, ':id' => $id]);
            return;
        }

        if (PhoneAuthHelper::findConsultantByPhone($conn, $e164)) return;
        $conn->prepare("
            INSERT INTO users (name, email, password_hash, role, title, category, bio, hourly_rate, avatar, is_online, phone)
            VALUES ('Demo Expert', :email, :pw, 'consultant', 'Demo account for app review', 'Career', :bio, 0, NULL, 0, :p)
        ")->execute([
            ':email' => 'review_expert_' . substr(hash('sha256', $e164 . microtime()), 0, 12) . '@' . self::DEMO_EMAIL_DOMAIN,
            ':pw'    => password_hash(bin2hex(random_bytes(32)), PASSWORD_BCRYPT),
            ':bio'   => 'This expert account exists only so app reviewers can test calls. It is not shown to other users.',
            ':p'     => $e164,
        ]);
    }

    /** SQL condition hiding the demo expert from everyone except the reviewer's user account. */
    public static function hideDemoExpertSql($conn) {
        $hide = "email NOT LIKE '%@" . self::DEMO_EMAIL_DOMAIN . "'";
        $auth = AuthHelper::validateToken(AuthHelper::getBearerToken());
        $reviewer = PhoneAuthHelper::normalizePhone(AppSettings::get('review_client_phone', ''));
        if (!$auth || !$reviewer || trim((string)AppSettings::get('review_login_code', '')) === '') return $hide;
        try {
            $stmt = $conn->prepare("SELECT phone FROM users WHERE id = :id");
            $stmt->execute([':id' => intval($auth['sub'] ?? 0)]);
            return $stmt->fetchColumn() === $reviewer ? '1 = 1' : $hide;
        } catch (PDOException $e) {
            return $hide;
        }
    }
}
