<?php
/**
 * User Profile Update API
 * Endpoint: POST /api/users/profile.php
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$authUser = AuthHelper::requireAuth();
$userId = $authUser['user_id'];

$input = ResponseHelper::getJsonInput();

$name       = trim($input['name'] ?? '');
$title      = trim($input['title'] ?? '');
$category   = trim($input['category'] ?? '');
$bio        = trim($input['bio'] ?? '');
$avatar     = trim($input['avatar'] ?? '');
$hourlyRate = isset($input['hourly_rate']) ? floatval($input['hourly_rate']) : null;
$isOnline   = isset($input['is_online']) ? intval($input['is_online']) : null;

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    $updates = [];
    $params = [':id' => $userId];

    if (!empty($name)) {
        $updates[] = "name = :name";
        $params[':name'] = $name;
    }
    if ($title !== '') {
        $updates[] = "title = :title";
        $params[':title'] = $title;
    }
    if ($category !== '') {
        $updates[] = "category = :category";
        $params[':category'] = $category;
    }
    if ($bio !== '') {
        $updates[] = "bio = :bio";
        $params[':bio'] = $bio;
    }
    if (!empty($avatar)) {
        $updates[] = "avatar = :avatar";
        $params[':avatar'] = $avatar;
    }
    if ($hourlyRate !== null) {
        $updates[] = "hourly_rate = :hourly_rate";
        $params[':hourly_rate'] = $hourlyRate;
    }
    if ($isOnline !== null) {
        $updates[] = "is_online = :is_online";
        $params[':is_online'] = $isOnline;
    }

    if (empty($updates)) {
        ResponseHelper::error("No fields to update", 422);
    }

    $sql = "UPDATE users SET " . implode(", ", $updates) . " WHERE id = :id";
    $stmt = $conn->prepare($sql);
    $stmt->execute($params);

    // Fetch updated user
    $getStmt = $conn->prepare("SELECT id, name, email, role, avatar, title, category, bio, hourly_rate, rating, reviews_count, is_online FROM users WHERE id = :id");
    $getStmt->execute([':id' => $userId]);
    $updatedUser = $getStmt->fetch();

    $updatedUser['id'] = intval($updatedUser['id']);
    $updatedUser['hourly_rate'] = floatval($updatedUser['hourly_rate']);
    $updatedUser['rating'] = floatval($updatedUser['rating']);
    $updatedUser['reviews_count'] = intval($updatedUser['reviews_count']);
    $updatedUser['is_online'] = intval($updatedUser['is_online']);

    ResponseHelper::success("Profile updated successfully", ['user' => $updatedUser]);
} catch (PDOException $e) {
    ResponseHelper::error("Failed to update profile: " . $e->getMessage(), 500);
}
