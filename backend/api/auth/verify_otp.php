<?php
/**
 * Verify OTP and sign in (creates the account on first login)
 * Endpoint: POST /api/auth/verify_otp.php
 * Body: { "phone": "9876543210", "code": "123456", "name": "optional", "expected_role": "client" }
 *   or, with the MSG91 widget: { "phone": "9876543210", "access_token": "<JWT from the widget>", ... }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/phone_auth_helper.php';
require_once __DIR__ . '/../../helpers/review_login_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$input        = ResponseHelper::getJsonInput();
$phone        = PhoneAuthHelper::normalizePhone($input['phone'] ?? '');
$code         = trim($input['code'] ?? '');
$accessToken  = trim((string)($input['access_token'] ?? ''));
$name         = trim($input['name'] ?? '');
$expectedRole = trim($input['expected_role'] ?? '');

if (!$phone) {
    ResponseHelper::error("Enter a valid mobile number.", 422);
}

$reviewKind = ReviewLoginHelper::kindFor($phone);
if ($reviewKind) {
    $conn = (new Database())->getConnection();
    if (!$conn) {
        ResponseHelper::error("Database connection failed.", 500);
    }
    $error = ReviewLoginHelper::checkCode($conn, $code);
    if ($error === null) {
        ReviewLoginHelper::prepareAccount($conn, $reviewKind, $phone);
    }
} elseif ($accessToken !== '') {
    // Code already checked in the app by the MSG91 widget; confirm its access token.
    if (!PhoneAuthHelper::widgetConfig()) {
        ResponseHelper::error("OTP service is not configured. Add MSG91 widget keys in Admin → API keys.", 500);
    }
    $error = PhoneAuthHelper::verifyWidgetToken($phone, $accessToken);
} elseif (!preg_match('/^\d{4,10}$/', $code)) {
    ResponseHelper::error("Enter the OTP you received.", 422);
} else {
    $error = PhoneAuthHelper::verifyOtp($phone, $code);
}
if ($error !== null) {
    ResponseHelper::error($error[0], $error[1]);
}

$conn = (new Database())->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection failed.", 500);
}

try {
    // Consultant app: sign in to the consultant account linked to this number; never create one.
    if ($expectedRole === 'consultant') {
        $consultant = PhoneAuthHelper::findConsultantByPhone($conn, $phone);
        if (!$consultant) {
            ResponseHelper::error("This number isn't registered as an Ank Talks consultant. Contact Ank Talks to link your number.", 403);
        }
        PhoneAuthHelper::respondWithUser($conn, intval($consultant['id']), "Login successful");
    }

    $email = PhoneAuthHelper::phoneEmail($phone);
    $stmt = $conn->prepare("SELECT id, role FROM users WHERE email = :email LIMIT 1");
    $stmt->execute([':email' => $email]);
    $existing = $stmt->fetch();

    if ($existing) {
        if ($expectedRole === 'client' && $existing['role'] !== 'client') {
            ResponseHelper::error("This number is registered as a Consultant. Please sign in using the Ank Talks Expert app.", 403);
        }
        if ($expectedRole === 'consultant' && $existing['role'] !== 'consultant') {
            ResponseHelper::error("This number is registered as a Client. Please sign in using the Ank Talks Client app.", 403);
        }
        PhoneAuthHelper::respondWithUser($conn, intval($existing['id']), "Login successful");
    }

    $userId = PhoneAuthHelper::createClient($conn, $name !== '' ? $name : 'Ank Talks User', $email, 'Client');
    PhoneAuthHelper::respondWithUser($conn, $userId, "Account created", 201);

} catch (PDOException $e) {
    ResponseHelper::error("Login failed: " . $e->getMessage(), 500);
}
