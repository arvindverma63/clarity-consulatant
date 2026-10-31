<?php
/**
 * Users Listing & Discovery API
 * Endpoint: GET /api/users/index.php
 * Query params: role (all|client|consultant), search (string)
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    ResponseHelper::error("Method Not Allowed. Use GET.", 405);
}

$role = trim($_GET['role'] ?? '');
$search = trim($_GET['search'] ?? '');

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    $where = [];
    $params = [];

    if (!empty($role) && in_array($role, ['client', 'consultant'])) {
        $where[] = "role = :role";
        $params[':role'] = $role;
    }

    if (!empty($search)) {
        $where[] = "(name LIKE :search OR email LIKE :search OR title LIKE :search OR category LIKE :search)";
        $params[':search'] = '%' . $search . '%';
    }

    $whereClause = !empty($where) ? "WHERE " . implode(" AND ", $where) : "";

    $sql = "
        SELECT id, name, email, role, avatar, title, category, bio, hourly_rate, rating, reviews_count, is_online, created_at
        FROM users
        {$whereClause}
        ORDER BY is_online DESC, rating DESC, id DESC
    ";

    $stmt = $conn->prepare($sql);
    $stmt->execute($params);
    $users = $stmt->fetchAll();

    foreach ($users as &$u) {
        $u['id'] = intval($u['id']);
        $u['hourly_rate'] = floatval($u['hourly_rate']);
        $u['rating'] = floatval($u['rating']);
        $u['reviews_count'] = intval($u['reviews_count']);
        $u['is_online'] = intval($u['is_online']);
    }

    ResponseHelper::success("Users retrieved successfully", [
        'count' => count($users),
        'users' => $users
    ]);
} catch (PDOException $e) {
    ResponseHelper::error("Failed to query users: " . $e->getMessage(), 500);
}
