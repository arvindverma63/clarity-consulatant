<?php
/**
 * Guest login. Reuses the same guest account for the same device.
 * Endpoint: POST /api/auth/guest.php
 * Body: { "device_id": "random-id-generated-by-the-app" }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/phone_auth_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$input = ResponseHelper::getJsonInput();
$deviceId = trim($input['device_id'] ?? '');

if (strlen($deviceId) < 16 || strlen($deviceId) > 128) {
    ResponseHelper::error("A valid device_id is required.", 422);
}

$conn = (new Database())->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection failed.", 500);
}

try {
    $email = 'guest_' . substr(hash('sha256', $deviceId), 0, 32) . '@' . PhoneAuthHelper::GUEST_EMAIL_DOMAIN;

    $stmt = $conn->prepare("SELECT id FROM users WHERE email = :email LIMIT 1");
    $stmt->execute([':email' => $email]);
    $existing = $stmt->fetch();

    if ($existing) {
        $conn->prepare("UPDATE users SET available_minutes = 0, wallet_balance = 0.00 WHERE id = :id AND email LIKE '%@guest.clarity.app'")
             ->execute([':id' => $existing['id']]);
        PhoneAuthHelper::respondWithUser($conn, intval($existing['id']), "Welcome back, guest");
    }

    $userId = PhoneAuthHelper::createClient($conn, 'Guest', $email, 'Guest');
    PhoneAuthHelper::respondWithUser($conn, $userId, "Guest session started", 201);

} catch (PDOException $e) {
    ResponseHelper::error("Guest login failed: " . $e->getMessage(), 500);
}
