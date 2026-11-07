<?php
/**
 * User Profile & Live Stats API
 * Endpoint: GET & POST /api/users/profile.php
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/phone_auth_helper.php';

ResponseHelper::initCors();

$authUser = AuthHelper::requireAuth();
$userId = intval($authUser['sub']); // token stores the user id in "sub"

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}
PhoneAuthHelper::ensurePhoneColumn($conn);

// -------------------------------------------------------------
// GET: Fetch Full Dynamic Profile & Computed Live Metrics
// -------------------------------------------------------------
if ($_SERVER['REQUEST_METHOD'] === 'GET') {
    try {
        $stmt = $conn->prepare("
            SELECT id, name, email, phone, role, avatar, title, category, bio, hourly_rate, rating, reviews_count, is_online, created_at
            FROM users
            WHERE id = :id
            LIMIT 1
        ");
        $stmt->execute([':id' => $userId]);
        $user = $stmt->fetch();

        if (!$user) {
            ResponseHelper::error("User not found", 404);
        }

        // 1. Calculate Real Dynamic Call Stats from call_sessions
        $callStatsStmt = $conn->prepare("
            SELECT 
                COUNT(*) as total_calls,
                COALESCE(SUM(duration_seconds), 0) as total_seconds,
                COALESCE(SUM(total_cost), 0) as total_revenue
            FROM call_sessions
            WHERE (caller_id = :id OR receiver_id = :id) AND status = 'ended'
        ");
        $callStatsStmt->execute([':id' => $userId]);
        $callStats = $callStatsStmt->fetch();

        $totalCalls = intval($callStats['total_calls']);
        $totalMinutes = round(intval($callStats['total_seconds']) / 60);
        $totalRevenue = floatval($callStats['total_revenue']);

        // 2. Fetch Recent Reviews
        $reviewsStmt = $conn->prepare("
            SELECT r.id, r.rating, r.comment, r.created_at, u.name as reviewer_name, u.avatar as reviewer_avatar
            FROM reviews r
            JOIN users u ON r.client_id = u.id
            WHERE r.consultant_id = :id
            ORDER BY r.id DESC
            LIMIT 5
        ");
        $reviewsStmt->execute([':id' => $userId]);
        $recentReviews = $reviewsStmt->fetchAll();

        // Type casting
        $user['id'] = intval($user['id']);
        $user['hourly_rate'] = floatval($user['hourly_rate']);
        $user['rating'] = floatval($user['rating']);
        $user['reviews_count'] = intval($user['reviews_count']);
        $user['is_online'] = intval($user['is_online']);

        // Real wallet balance from the users table (0 if the wallet columns don't exist yet).
        $walletBalance = 0.0;
        try {
            $balStmt = $conn->prepare("SELECT wallet_balance FROM users WHERE id = :id");
            $balStmt->execute([':id' => $userId]);
            $walletBalance = floatval($balStmt->fetchColumn() ?: 0);
        } catch (PDOException $e) {
            $walletBalance = 0.0;
        }

        ResponseHelper::success("Profile retrieved", [
            'user' => $user,
            'stats' => [
                'total_calls' => $totalCalls,
                'total_minutes' => $totalMinutes,
                'total_revenue' => $totalRevenue,
                'wallet_balance' => $walletBalance,
                'rating' => $user['rating'],
                'reviews_count' => $user['reviews_count'],
            ],
            'recent_reviews' => $recentReviews
        ]);
    } catch (PDOException $e) {
        ResponseHelper::error("Failed to query profile: " . $e->getMessage(), 500);
    }
}

// -------------------------------------------------------------
// POST: Dynamic Profile Updates (Name, Title, Category, Bio, Rate, Status, Avatar)
// -------------------------------------------------------------
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $input = ResponseHelper::getJsonInput();

    $name       = isset($input['name']) ? trim($input['name']) : null;
    $title      = isset($input['title']) ? trim($input['title']) : null;
    $category   = isset($input['category']) ? trim($input['category']) : null;
    $bio        = isset($input['bio']) ? trim($input['bio']) : null;
    $avatar     = isset($input['avatar']) ? trim($input['avatar']) : null;
    $hourlyRate  = isset($input['hourly_rate']) ? floatval($input['hourly_rate']) : null;
    $isOnline    = isset($input['is_online']) ? intval($input['is_online']) : null;
    $deviceToken = isset($input['device_token']) ? trim($input['device_token']) : null;

    try {
        $updates = [];
        $params = [':id' => $userId];

        if ($name !== null && !empty($name)) {
            $updates[] = "name = :name";
            $params[':name'] = $name;
        }
        if ($title !== null) {
            $updates[] = "title = :title";
            $params[':title'] = $title;
        }
        if ($category !== null) {
            $updates[] = "category = :category";
            $params[':category'] = $category;
        }
        if ($bio !== null) {
            $updates[] = "bio = :bio";
            $params[':bio'] = $bio;
        }
        if ($avatar !== null && !empty($avatar)) {
            $updates[] = "avatar = :avatar";
            $params[':avatar'] = $avatar;
        }
        if ($hourlyRate !== null && $hourlyRate > 0) {
            $updates[] = "hourly_rate = :hourly_rate";
            $params[':hourly_rate'] = $hourlyRate;
        }
        if ($isOnline !== null) {
            $updates[] = "is_online = :is_online";
            $params[':is_online'] = $isOnline;
        }
        if ($deviceToken !== null && !empty($deviceToken)) {
            $updates[] = "device_token = :device_token";
            $params[':device_token'] = $deviceToken;
        }

        if (empty($updates)) {
            ResponseHelper::error("No fields provided for update", 422);
        }

        $sql = "UPDATE users SET " . implode(", ", $updates) . " WHERE id = :id";
        $stmt = $conn->prepare($sql);
        $stmt->execute($params);

        // Fetch refreshed user
        $getStmt = $conn->prepare("SELECT id, name, email, phone, role, avatar, title, category, bio, hourly_rate, rating, reviews_count, is_online FROM users WHERE id = :id");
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
}
