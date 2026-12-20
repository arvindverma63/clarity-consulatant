<?php
/**
 * Authentication and Token Helper
 */

require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/response.php';

class AuthHelper {
    private static $secret = 'clarity_secret_key_2026_secure_consultant_token';

    public static function generateToken($userId, $email, $role) {
        $header = base64_encode(json_encode(['typ' => 'JWT', 'alg' => 'HS256']));
        $payload = base64_encode(json_encode([
            'sub'   => $userId,
            'email' => $email,
            'role'  => $role,
            'iat'   => time(),
            'exp'   => time() + (30 * 24 * 60 * 60) // 30 days validity
        ]));
        $signature = hash_hmac('sha256', "$header.$payload", self::$secret, true);
        $encodedSignature = base64_encode($signature);

        return "$header.$payload.$encodedSignature";
    }

    public static function getBearerToken() {
        $headers = null;
        if (isset($_SERVER['Authorization'])) {
            $headers = trim($_SERVER["Authorization"]);
        } else if (isset($_SERVER['HTTP_AUTHORIZATION'])) {
            $headers = trim($_SERVER["HTTP_AUTHORIZATION"]);
        } else if (function_exists('apache_request_headers')) {
            $requestHeaders = apache_request_headers();
            $requestHeaders = array_combine(array_map('ucwords', array_keys($requestHeaders)), array_values($requestHeaders));
            if (isset($requestHeaders['Authorization'])) {
                $headers = trim($requestHeaders['Authorization']);
            }
        }

        if (!empty($headers)) {
            if (preg_match('/Bearer\s(\S+)/', $headers, $matches)) {
                return $matches[1];
            }
        }
        return null;
    }

    public static function validateToken($token) {
        if (!$token) return null;

        $parts = explode('.', $token);
        if (count($parts) !== 3) return null;

        list($header, $payload, $signature) = $parts;
        $validSignature = base64_encode(hash_hmac('sha256', "$header.$payload", self::$secret, true));

        if (!hash_equals($validSignature, $signature)) {
            return null;
        }

        $decodedPayload = json_decode(base64_decode($payload), true);
        if (!$decodedPayload || !isset($decodedPayload['exp'])) {
            return null;
        }

        if ($decodedPayload['exp'] < time()) {
            return null; // Expired
        }

        return $decodedPayload;
    }

    public static function requireAuth() {
        $token = self::getBearerToken();
        if (!$token) {
            ResponseHelper::error("Unauthorized: Missing Bearer Token", 401);
        }

        $payload = self::validateToken($token);
        if (!$payload) {
            ResponseHelper::error("Unauthorized: Invalid or expired token", 401);
        }

        if (self::isDeletedAccount(intval($payload['sub'] ?? 0))) {
            ResponseHelper::error("This account has been deleted.", 401);
        }

        return $payload;
    }

    // Tokens are stateless, so a deleted account's token stays valid until it expires unless checked here.
    private static function isDeletedAccount($userId) {
        require_once __DIR__ . '/account_deletion_helper.php';
        $conn = (new Database())->getConnection();
        if (!$conn || $userId <= 0) return false;
        try {
            $stmt = $conn->prepare("SELECT email FROM users WHERE id = :id");
            $stmt->execute([':id' => $userId]);
            $email = $stmt->fetchColumn();
            return $email !== false && AccountDeletionHelper::isDeletedEmail($email);
        } catch (PDOException $e) {
            return false;
        }
    }
}
