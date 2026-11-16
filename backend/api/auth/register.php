<?php
/**
 * Register API
 * Endpoint: POST /api/auth/register.php
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/wallet_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$input = ResponseHelper::getJsonInput();

$name     = trim($input['name'] ?? '');
$email    = trim($input['email'] ?? '');
$password = trim($input['password'] ?? '');
$role     = trim($input['role'] ?? 'client');
$title    = trim($input['title'] ?? '');
$category = trim($input['category'] ?? '');
$avatar   = trim($input['avatar'] ?? '');
$hourlyRate = floatval($input['hourly_rate'] ?? 50.00);

if (empty($name) || empty($email) || empty($password)) {
    ResponseHelper::error("Name, email, and password are required.", 422);
}

if (empty($avatar)) {
    ResponseHelper::error("Profile photo is compulsory. Please upload or choose a profile photo.", 422);
}

if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
    ResponseHelper::error("Invalid email format.", 422);
}

if (strlen($password) < 6) {
    ResponseHelper::error("Password must be at least 6 characters long.", 422);
}

if (!in_array($role, ['client', 'consultant'])) {
    $role = 'client';
}

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database connection failed. Please ensure MySQL service is reachable.", 500);
}

try {
    // Check if email already exists
    $checkStmt = $conn->prepare("SELECT id FROM users WHERE email = :email LIMIT 1");
    $checkStmt->execute([':email' => $email]);
    if ($checkStmt->fetch()) {
        ResponseHelper::error("An account with this email already exists.", 409);
    }

    $passwordHash = password_hash($password, PASSWORD_BCRYPT);

    try {
        WalletHelper::ensureSchema($conn, $dbInstance->getDriver());
    } catch (Exception $e) {}

    $freeBonus = max(0, intval(AppSettings::get('free_minutes_new_user', '1')));
    $initialMinutes = ($role === 'client') ? $freeBonus : 0;

    $stmt = $conn->prepare("
        INSERT INTO users (name, email, password_hash, role, title, category, hourly_rate, avatar, is_online, available_minutes, wallet_balance)
        VALUES (:name, :email, :password_hash, :role, :title, :category, :hourly_rate, :avatar, 1, :mins, 0.00)
    ");

    $stmt->execute([
        ':name'          => $name,
        ':email'         => $email,
        ':password_hash' => $passwordHash,
        ':role'          => $role,
        ':title'         => $title ?: ($role === 'consultant' ? 'Professional Consultant' : 'Client'),
        ':category'      => $category ?: ($role === 'consultant' ? 'General' : ''),
        ':hourly_rate'   => $hourlyRate,
        ':avatar'        => $avatar,
        ':mins'          => $initialMinutes,
    ]);

    $userId = $conn->lastInsertId();

    if ($initialMinutes > 0) {
        try {
            $conn->prepare("
                INSERT INTO wallet_transactions (user_id, type, amount_inr, minutes_added, description)
                VALUES (:uid, 'credit', 0.00, :mins, :desc)
            ")->execute([
                ':uid'  => $userId,
                ':mins' => $initialMinutes,
                ':desc' => 'Welcome Bonus: 1 free consultation minute',
            ]);
        } catch (Exception $e) {}
    }
    $token = AuthHelper::generateToken($userId, $email, $role);

    ResponseHelper::success("Registration successful", [
        'user' => [
            'id'          => intval($userId),
            'name'        => $name,
            'email'       => $email,
            'role'        => $role,
            'title'       => $title,
            'category'    => $category,
            'hourly_rate' => $hourlyRate,
            'avatar'      => $avatar,
            'is_online'   => 1
        ],
        'token' => $token
    ], 201);

} catch (PDOException $e) {
    ResponseHelper::error("Registration error: " . $e->getMessage(), 500);
}
