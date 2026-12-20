<?php
/**
 * Consultants List API
 * Endpoint: GET /api/consultants/index.php
 * Query Params: ?category=Technology&search=Alex&is_online=1
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/review_login_helper.php';

ResponseHelper::initCors();

$category  = trim($_GET['category'] ?? '');
$search    = trim($_GET['search'] ?? '');
$isOnline  = isset($_GET['is_online']) ? intval($_GET['is_online']) : null;
$sort      = trim($_GET['sort'] ?? 'rating');

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    $sql = "
        SELECT id, name, email, avatar, title, category, bio, hourly_rate, rating, reviews_count, is_online
        FROM users
        WHERE role = 'consultant' AND " . ReviewLoginHelper::hideDemoExpertSql($conn) . "
    ";
    $params = [];

    if (!empty($category) && strtolower($category) !== 'all') {
        $sql .= " AND LOWER(category) = LOWER(:category)";
        $params[':category'] = $category;
    }

    if (!empty($search)) {
        $sql .= " AND (name LIKE :search OR title LIKE :search2 OR bio LIKE :search3)";
        $params[':search']  = "%$search%";
        $params[':search2'] = "%$search%";
        $params[':search3'] = "%$search%";
    }

    if ($isOnline !== null) {
        $sql .= " AND is_online = :is_online";
        $params[':is_online'] = $isOnline;
    }

    switch ($sort) {
        case 'price_asc':
            $sql .= " ORDER BY hourly_rate ASC, rating DESC";
            break;
        case 'price_desc':
            $sql .= " ORDER BY hourly_rate DESC, rating DESC";
            break;
        case 'reviews':
            $sql .= " ORDER BY reviews_count DESC, rating DESC";
            break;
        case 'rating':
        default:
            $sql .= " ORDER BY rating DESC, reviews_count DESC";
            break;
    }

    $stmt = $conn->prepare($sql);
    $stmt->execute($params);
    $consultants = $stmt->fetchAll();

    foreach ($consultants as &$c) {
        $c['id'] = intval($c['id']);
        $c['hourly_rate'] = floatval($c['hourly_rate']);
        $c['rating'] = floatval($c['rating']);
        $c['reviews_count'] = intval($c['reviews_count']);
        $c['is_online'] = intval($c['is_online']);
    }

    ResponseHelper::success("Consultants retrieved", [
        'count'       => count($consultants),
        'consultants' => $consultants
    ]);

} catch (PDOException $e) {
    ResponseHelper::error("Failed to query consultants: " . $e->getMessage(), 500);
}
