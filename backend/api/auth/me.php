<?php
/**
 * Current User Profile API
 * Endpoint: GET /api/auth/me.php
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';

ResponseHelper::initCors();

$auth = AuthHelper::requireAuth();
$userId = $auth['sub'];

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database connection failed", 500);
}

try {
    $stmt = $conn->prepare("
        SELECT id, name, email, role, avatar, title, category, bio, hourly_rate, rating, reviews_count, is_online, created_at
        FROM users
        WHERE id = :id
        LIMIT 1
    ");
    $stmt->execute([':id' => $userId]);
    $user = $stmt->fetch();

    if (!$user) {
        ResponseHelper::error("User not found", 404);
    }

    $user['id'] = intval($user['id']);
    $user['hourly_rate'] = floatval($user['hourly_rate']);
    $user['rating'] = floatval($user['rating']);
    $user['reviews_count'] = intval($user['reviews_count']);
    $user['is_online'] = intval($user['is_online']);

    ResponseHelper::success("User profile retrieved", ['user' => $user]);

} catch (PDOException $e) {
    ResponseHelper::error("Error: " . $e->getMessage(), 500);
}
