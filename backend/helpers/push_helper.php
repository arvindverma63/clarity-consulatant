<?php
/**
 * Firebase Cloud Messaging (HTTP v1) sender.
 *
 * The legacy FCM API (fcm.googleapis.com/fcm/send + server key) was shut down by Google in 2024.
 * v1 needs a Firebase service account: Firebase console -> Project settings -> Service accounts ->
 * Generate new private key. Paste that JSON into Admin -> API Keys ("Firebase service account").
 * Without it, push is skipped (chat still works by polling).
 */

require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/settings.php';

class PushHelper {
    /** @return array|null decoded service account JSON */
    private static function serviceAccount() {
        $raw = AppSettings::get('firebase_service_account');
        if (!$raw) return null;
        $sa = json_decode($raw, true);
        if (!is_array($sa) || empty($sa['client_email']) || empty($sa['private_key']) || empty($sa['project_id'])) {
            error_log('PushHelper: firebase_service_account is not valid service-account JSON');
            return null;
        }
        return $sa;
    }

    public static function isConfigured() {
        return self::serviceAccount() !== null;
    }

    private static function b64url($data) {
        return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
    }

    /** OAuth2 access token for FCM, cached in app_settings until shortly before expiry. */
    private static function accessToken($sa) {
        $cached = AppSettings::get('fcm_access_token');
        $exp = intval(AppSettings::get('fcm_access_token_exp', 0));
        if ($cached && $exp > time() + 120) return $cached;

        $now = time();
        $header = self::b64url(json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
        $claims = self::b64url(json_encode([
            'iss'   => $sa['client_email'],
            'scope' => 'https://www.googleapis.com/auth/firebase.messaging',
            'aud'   => $sa['token_uri'] ?? 'https://oauth2.googleapis.com/token',
            'iat'   => $now,
            'exp'   => $now + 3600,
        ]));
        $signature = '';
        if (!openssl_sign("$header.$claims", $signature, $sa['private_key'], OPENSSL_ALGO_SHA256)) {
            error_log('PushHelper: could not sign JWT with service account key');
            return null;
        }
        $jwt = "$header.$claims." . self::b64url($signature);

        $ch = curl_init($sa['token_uri'] ?? 'https://oauth2.googleapis.com/token');
        curl_setopt_array($ch, [
            CURLOPT_POST           => true,
            CURLOPT_POSTFIELDS     => http_build_query([
                'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                'assertion'  => $jwt,
            ]),
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_TIMEOUT        => 15,
        ]);
        $res = json_decode((string)curl_exec($ch), true);
        curl_close($ch);

        if (empty($res['access_token'])) {
            error_log('PushHelper: token exchange failed: ' . json_encode($res));
            return null;
        }

        $conn = (new Database())->getConnection();
        if ($conn) {
            AppSettings::set($conn, 'fcm_access_token', $res['access_token']);
            AppSettings::set($conn, 'fcm_access_token_exp', (string)($now + intval($res['expires_in'] ?? 3600)));
        }
        return $res['access_token'];
    }

    /**
     * Send a push to one device token.
     * @param array $data  string key/values delivered to the app
     * @return array ['sent' => bool, 'reason' => string|null, 'http_code' => int|null]
     */
    /**
     * @param bool $dataOnly  When true, omit the notification block so the app's background
     *                        handler fires even when the app is killed (required for call pushes).
     */
    public static function send($deviceToken, $title, $body, array $data, $channelId, $sound = null, bool $dataOnly = false) {
        if (empty($deviceToken)) return ['sent' => false, 'reason' => 'no_device_token', 'http_code' => null];
        $sa = self::serviceAccount();
        if (!$sa) return ['sent' => false, 'reason' => 'push_not_configured', 'http_code' => null];
        $token = self::accessToken($sa);
        if (!$token) return ['sent' => false, 'reason' => 'auth_failed', 'http_code' => null];

        // Merge title/body into data so the background handler can read them
        $dataWithMeta = array_map('strval', array_merge(['title' => $title, 'body' => $body], $data));

        $msgBody = ['token' => $deviceToken, 'data' => $dataWithMeta];

        if (!$dataOnly) {
            $androidNotification = ['channel_id' => $channelId];
            if ($sound) $androidNotification['sound'] = $sound;
            $msgBody['notification'] = ['title' => $title, 'body' => $body];
            $msgBody['android'] = ['priority' => 'HIGH', 'notification' => $androidNotification];
        } else {
            // Data-only: Android must still deliver at high priority and wake the device
            $msgBody['android'] = ['priority' => 'HIGH'];
        }

        $message = ['message' => $msgBody];

        $ch = curl_init("https://fcm.googleapis.com/v1/projects/{$sa['project_id']}/messages:send");
        curl_setopt_array($ch, [
            CURLOPT_POST           => true,
            CURLOPT_POSTFIELDS     => json_encode($message),
            CURLOPT_HTTPHEADER     => ['Authorization: Bearer ' . $token, 'Content-Type: application/json'],
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_TIMEOUT        => 15,
        ]);
        $res = curl_exec($ch);
        $code = curl_getinfo($ch, CURLINFO_HTTP_CODE);
        curl_close($ch);

        if ($code >= 200 && $code < 300) return ['sent' => true, 'reason' => null, 'http_code' => $code];
        error_log("PushHelper: FCM send failed ($code): $res");
        return ['sent' => false, 'reason' => 'fcm_error', 'http_code' => $code];
    }
}
