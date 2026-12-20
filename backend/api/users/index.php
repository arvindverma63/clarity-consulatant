<?php
/**
 * Users Listing & Discovery API
 * Endpoint: GET /api/users/index.php
 * Query params: role (all|client|consultant), search (string)
 *
 * Privacy: anyone (including unauthenticated callers and clients) only sees consultants.
 * Consultants and admins with a valid Bearer token may also list clients.
 * Email addresses are never returned (phone/guest accounts store the phone number there),
 * and neither are phone numbers. Guest accounts are not listed.
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/review_login_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    ResponseHelper::error("Method Not Allowed. Use GET.", 405);
}

$role = trim($_GET['role'] ?? '');
$search = trim($_GET['search'] ?? '');

$auth = AuthHelper::validateToken(AuthHelper::getBearerToken());
$canSeeClients = $auth && in_array($auth['role'] ?? '', ['consultant', 'admin'], true);

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    $where = [];
    $params = [];

    if ($canSeeClients && in_array($role, ['client', 'consultant'], true)) {
        $where[] = "role = :role";
        $params[':role'] = $role;
    } elseif ($canSeeClients) {
        $where[] = "role IN ('client', 'consultant')";
    } else {
        $where[] = "role = 'consultant'";
    }

    // Guest accounts have no name or way to follow up, so they're not listed.
    $where[] = "NOT (role = 'client' AND email LIKE '%@guest.clarity.app')";
    $where[] = ReviewLoginHelper::hideDemoExpertSql($conn);

    if (!empty($search)) {
        // Separate placeholders: MySQL with native prepares rejects a reused name.
        $where[] = "(name LIKE :s1 OR title LIKE :s2 OR category LIKE :s3)";
        $like = '%' . $search . '%';
        $params[':s1'] = $like;
        $params[':s2'] = $like;
        $params[':s3'] = $like;
    }

    $sql = "
        SELECT id, name, role, avatar, title, category, bio, hourly_rate, rating, reviews_count, is_online, created_at
        FROM users
        WHERE " . implode(" AND ", $where) . "
        ORDER BY is_online DESC, rating DESC, id DESC
        LIMIT 300
    ";

    $stmt = $conn->prepare($sql);
    $stmt->execute($params);
    $users = $stmt->fetchAll();

    foreach ($users as &$u) {
        $u['id'] = intval($u['id']);
        $u['email'] = '';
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
