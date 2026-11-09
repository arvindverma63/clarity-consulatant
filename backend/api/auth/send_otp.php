<?php
/**
 * Send OTP via SMS (Twilio Verify)
 * Endpoint: POST /api/auth/send_otp.php
 * Body: { "phone": "9876543210" }  (10 digits = +91, or full E.164)
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/phone_auth_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$input = ResponseHelper::getJsonInput();
$phone = PhoneAuthHelper::normalizePhone($input['phone'] ?? '');

if (!$phone) {
    ResponseHelper::error("Enter a valid mobile number.", 422);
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

list($status, $body) = PhoneAuthHelper::twilioVerify('Verifications', [
    'To'      => $phone,
    'Channel' => 'sms',
]);

if ($status >= 200 && $status < 300) {
    ResponseHelper::success("OTP sent to {$phone}", ['phone' => $phone]);
}

$msg = $body['message'] ?? 'Failed to send OTP.';
ResponseHelper::error("Could not send OTP: {$msg}", $status === 429 ? 429 : 400);
