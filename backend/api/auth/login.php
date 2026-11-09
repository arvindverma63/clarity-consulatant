<?php
/**
 * Login API
 * Endpoint: POST /api/auth/login.php
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$input = ResponseHelper::getJsonInput();

$email         = trim($input['email'] ?? '');
$password      = trim($input['password'] ?? '');
$expectedRole  = trim($input['expected_role'] ?? $input['role'] ?? '');

if (empty($email) || empty($password)) {
    ResponseHelper::error("Email and password are required.", 422);
}

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database connection failed. Check database credentials.", 500);
}

try {
    $stmt = $conn->prepare("
        SELECT id, name, email, password_hash, role, avatar, title, category, bio, hourly_rate, rating, reviews_count, is_online
        FROM users
        WHERE email = :email
        LIMIT 1
    ");
    $stmt->execute([':email' => $email]);
    $user = $stmt->fetch();

    if (!$user || !password_verify($password, $user['password_hash'])) {
        ResponseHelper::error("Invalid email or password.", 401);
    }

    // Role Enforcement: Ensure user logs into the correct application
    if (!empty($expectedRole)) {
        if ($expectedRole === 'client' && $user['role'] !== 'client') {
            ResponseHelper::error("This account is registered as a Consultant. Please sign in using the Ank Talks Expert app.", 403);
        } else if ($expectedRole === 'consultant' && $user['role'] !== 'consultant') {
            ResponseHelper::error("This account is registered as a Client. Please sign in using the Ank Talks Client app.", 403);
        }
    }

    // Update online status
    $updateStmt = $conn->prepare("UPDATE users SET is_online = 1 WHERE id = :id");
    $updateStmt->execute([':id' => $user['id']]);

    unset($user['password_hash']);
    $user['id'] = intval($user['id']);
    $user['hourly_rate'] = floatval($user['hourly_rate']);
    $user['rating'] = floatval($user['rating']);
    $user['reviews_count'] = intval($user['reviews_count']);
    $user['is_online'] = 1;

    $token = AuthHelper::generateToken($user['id'], $user['email'], $user['role']);

    ResponseHelper::success("Login successful", [
        'user'  => $user,
        'token' => $token
    ]);

} catch (PDOException $e) {
    ResponseHelper::error("Login failed: " . $e->getMessage(), 500);
}
