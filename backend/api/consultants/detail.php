<?php
/**
 * Consultant Detail API
 * Endpoint: GET /api/consultants/detail.php?id=1
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';

ResponseHelper::initCors();

$id = intval($_GET['id'] ?? 0);
if ($id <= 0) {
    ResponseHelper::error("Valid consultant ID is required.", 400);
}

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    $stmt = $conn->prepare("
        SELECT id, name, email, avatar, title, category, bio, hourly_rate, rating, reviews_count, is_online, created_at
        FROM users
        WHERE id = :id AND role = 'consultant'
        LIMIT 1
    ");
    $stmt->execute([':id' => $id]);
    $consultant = $stmt->fetch();

    if (!$consultant) {
        ResponseHelper::error("Consultant not found", 404);
    }

    $consultant['id'] = intval($consultant['id']);
    $consultant['hourly_rate'] = floatval($consultant['hourly_rate']);
    $consultant['rating'] = floatval($consultant['rating']);
    $consultant['reviews_count'] = intval($consultant['reviews_count']);
    $consultant['is_online'] = intval($consultant['is_online']);

    // Fetch reviews
    $revStmt = $conn->prepare("
        SELECT r.id, r.rating, r.comment, r.created_at, u.name as client_name, u.avatar as client_avatar
        FROM reviews r
        JOIN users u ON r.client_id = u.id
        WHERE r.consultant_id = :cid
        ORDER BY r.created_at DESC
        LIMIT 10
    ");
    $revStmt->execute([':cid' => $id]);
    $reviews = $revStmt->fetchAll();

    $consultant['reviews'] = $reviews;

    ResponseHelper::success("Consultant details retrieved", ['consultant' => $consultant]);

} catch (PDOException $e) {
    ResponseHelper::error("Error: " . $e->getMessage(), 500);
}
