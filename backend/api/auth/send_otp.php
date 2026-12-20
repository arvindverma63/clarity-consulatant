<?php
/**
 * Send OTP via SMS (MSG91, or Twilio Verify if MSG91 isn't configured)
 * Endpoint: POST /api/auth/send_otp.php
 * Body: { "phone": "9876543210" }  (10 digits = +91, or full E.164)
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/phone_auth_helper.php';
require_once __DIR__ . '/../../helpers/review_login_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$input = ResponseHelper::getJsonInput();
$phone = PhoneAuthHelper::normalizePhone($input['phone'] ?? '');

if (!$phone) {
    ResponseHelper::error("Enter a valid mobile number.", 422);
}

// App store reviewer numbers: no SMS; the fixed review code is checked in verify_otp.php.
if (ReviewLoginHelper::kindFor($phone)) {
    ResponseHelper::success("OTP sent to {$phone}", ['phone' => $phone]);
}

// Consultant app: only numbers linked to a consultant account may sign in (checked before spending an SMS).
if (trim($input['expected_role'] ?? '') === 'consultant') {
    $conn = (new Database())->getConnection();
    if (!$conn) {
        ResponseHelper::error("Database connection failed.", 500);
    }
    if (!PhoneAuthHelper::findConsultantByPhone($conn, $phone)) {
        ResponseHelper::error("This number isn't registered as an Ank Talks consultant. Contact Ank Talks to link your number.", 403);
    }
}

// MSG91 widget: the app sends the code itself with MSG91's SDK.
$widget = PhoneAuthHelper::widgetConfig();
if ($widget) {
    ResponseHelper::success("Send the code with the MSG91 widget", ['phone' => $phone, 'widget' => $widget]);
}

$error = PhoneAuthHelper::sendOtp($phone);
if ($error === null) {
    ResponseHelper::success("OTP sent to {$phone}", ['phone' => $phone]);
}
ResponseHelper::error($error[0], $error[1]);
