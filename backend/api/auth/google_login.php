<?php
/**
 * Sign in with Google (creates a client account on first sign-in).
 * Endpoint: POST /api/auth/google_login.php
 * Body: { "id_token": "<Google ID token>", "expected_role": "client" | "consultant" }
 *
 * Consultants are never created here: the Gmail must be linked to a consultant in
 * Admin -> Consultants (or be that consultant's email address).
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/phone_auth_helper.php';
require_once __DIR__ . '/../../helpers/google_auth_helper.php';

ResponseHelper::initCors();
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$input = ResponseHelper::getJsonInput();
$idToken = trim((string)($input['id_token'] ?? ''));
$expectedRole = trim((string)($input['expected_role'] ?? 'client'));

if ($idToken === '') {
    ResponseHelper::error("Google sign-in failed. Please try again.", 422);
}
$clientIds = GoogleAuthHelper::clientIds();
if (!$clientIds) {
    ResponseHelper::error("Google sign-in is not set up yet. Add the Google web client ID in Admin → API keys.", 500);
}

list($status, $info) = GoogleAuthHelper::tokenInfo($idToken);
$google = GoogleAuthHelper::checkTokenInfo($status, $info, $clientIds, time());
if (isset($google['error'])) {
    ResponseHelper::error($google['error'], $google['status']);
}

$conn = (new Database())->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection failed.", 500);
}

try {
    GoogleAuthHelper::ensureColumn($conn);
    $user = GoogleAuthHelper::findUser($conn, $google['email']);

    if ($expectedRole === 'consultant') {
        if (!$user || $user['role'] !== 'consultant') {
            ResponseHelper::error("{$google['email']} isn't linked to an Ank Talks consultant account. Ask the Ank Talks team to link your Gmail.", 403);
        }
        PhoneAuthHelper::respondWithUser($conn, intval($user['id']), "Login successful");
    }

    if ($user) {
        if ($user['role'] !== 'client') {
            ResponseHelper::error("This Google account belongs to a consultant. Please sign in with the Ank Talks Expert app.", 403);
        }
        $conn->prepare("UPDATE users SET google_email = :g WHERE id = :id AND google_email IS NULL")
             ->execute([':g' => $google['email'], ':id' => $user['id']]);
        PhoneAuthHelper::respondWithUser($conn, intval($user['id']), "Login successful");
    }

    $name = $google['name'] !== '' ? $google['name'] : strstr($google['email'], '@', true);
    $userId = PhoneAuthHelper::createClient($conn, $name, $google['email'], 'Client');
    $conn->prepare("UPDATE users SET google_email = :g, avatar = :a WHERE id = :id")
         ->execute([':g' => $google['email'], ':a' => $google['picture'] !== '' ? $google['picture'] : null, ':id' => $userId]);
    PhoneAuthHelper::respondWithUser($conn, $userId, "Account created", 201);
} catch (PDOException $e) {
    ResponseHelper::error("Login failed: " . $e->getMessage(), 500);
}
