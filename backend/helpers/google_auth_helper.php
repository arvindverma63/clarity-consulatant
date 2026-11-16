<?php
/**
 * Google sign-in. The app signs in with Google and sends us the ID token; Google's tokeninfo
 * endpoint confirms it, and we check it was issued for our app (the web client ID saved in
 * app_settings "google_web_client_id") before signing the user in.
 */

require_once __DIR__ . '/settings.php';
require_once __DIR__ . '/response.php';

class GoogleAuthHelper {
    /** Adds users.google_email (the Gmail a user signs in with) if missing. */
    public static function ensureColumn($conn) {
        try {
            $conn->query("SELECT google_email FROM users LIMIT 1");
        } catch (PDOException $e) {
            $conn->exec("ALTER TABLE users ADD COLUMN google_email VARCHAR(190) NULL");
        }
    }

    /** Client IDs our apps request tokens for; several may be saved, separated by commas. */
    public static function clientIds() {
        $raw = (string)AppSettings::get('google_web_client_id', '');
        $ids = array_values(array_filter(array_map('trim', explode(',', $raw))));
        if (empty($ids)) {
            $ids = ['423755670572-j33e8rkt0th7n9dbr8oo105urobimjap.apps.googleusercontent.com'];
        }
        return $ids;
    }

    /** Asks Google to check the token. Returns [httpStatus, decodedBody]. */
    public static function tokenInfo($idToken) {
        $ch = curl_init('https://oauth2.googleapis.com/tokeninfo?id_token=' . urlencode($idToken));
        curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 15]);
        $raw = curl_exec($ch);
        $status = curl_getinfo($ch, CURLINFO_HTTP_CODE);
        $err = curl_error($ch);
        curl_close($ch);
        if ($raw === false) {
            ResponseHelper::error("Could not reach Google: " . $err, 502);
        }
        return [$status, json_decode($raw, true) ?: []];
    }

    /**
     * Checks Google's answer. Returns ['email' => ..., 'name' => ..., 'picture' => ...]
     * or ['error' => message, 'status' => httpStatus].
     */
    public static function checkTokenInfo($status, $info, array $clientIds, $now) {
        if ($status !== 200 || empty($info['aud'])) {
            return ['error' => 'Google sign-in expired. Please try again.', 'status' => 401];
        }
        if (!in_array($info['aud'], $clientIds, true)) {
            error_log('Google sign-in: token issued for another client ID: ' . $info['aud']);
            return ['error' => 'This Google sign-in is not for Ank Talks.', 'status' => 401];
        }
        if (!in_array($info['iss'] ?? '', ['accounts.google.com', 'https://accounts.google.com'], true)) {
            return ['error' => 'Google sign-in could not be verified.', 'status' => 401];
        }
        if (intval($info['exp'] ?? 0) < $now) {
            return ['error' => 'Google sign-in expired. Please try again.', 'status' => 401];
        }
        $email = strtolower(trim((string)($info['email'] ?? '')));
        $verified = ($info['email_verified'] ?? '') === true || ($info['email_verified'] ?? '') === 'true';
        if ($email === '' || !$verified) {
            return ['error' => 'Your Google account email is not verified.', 'status' => 401];
        }
        return [
            'email'   => $email,
            'name'    => trim((string)($info['name'] ?? '')),
            'picture' => trim((string)($info['picture'] ?? '')),
        ];
    }

    /** Account already using this Gmail (linked, or as its email address), or null. */
    public static function findUser($conn, $email) {
        $stmt = $conn->prepare("SELECT id, role FROM users WHERE LOWER(google_email) = :g LIMIT 1");
        $stmt->execute([':g' => $email]);
        $user = $stmt->fetch();
        if ($user) return $user;
        $stmt = $conn->prepare("SELECT id, role FROM users WHERE LOWER(email) = :e LIMIT 1");
        $stmt->execute([':e' => $email]);
        return $stmt->fetch() ?: null;
    }
}
