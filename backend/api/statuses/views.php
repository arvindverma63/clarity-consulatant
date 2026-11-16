<?php
/**
 * Get Viewers of a Specific Status
 * Endpoint: GET /api/statuses/views.php?status_id=123
 * Only the owner of the status can inspect viewers.
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/status_helper.php';

ResponseHelper::initCors();
if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    ResponseHelper::error("Method Not Allowed. Use GET.", 405);
}

$auth = AuthHelper::requireAuth();
$userId = (int)$auth['sub'];

$statusId = (int)($_GET['status_id'] ?? 0);
if ($statusId <= 0) {
    ResponseHelper::error("Valid status_id is required.", 422);
}

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    StatusHelper::ensureSchema($conn, $db->getDriver());

    $stmt = $conn->prepare("SELECT * FROM statuses WHERE id = :id AND deleted_at IS NULL LIMIT 1");
    $stmt->execute([':id' => $statusId]);
    $status = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$status) {
        ResponseHelper::error("Status not found or expired.", 404);
    }

    if ((int)$status['consultant_id'] !== $userId) {
        ResponseHelper::error("You can only view audience details for your own status updates.", 403);
    }

    $viewersStmt = $conn->prepare("
        SELECT sv.viewer_id, sv.viewed_at, u.name, u.avatar, u.role, u.title
        FROM status_views sv
        JOIN users u ON u.id = sv.viewer_id
        WHERE sv.status_id = :sid
        ORDER BY sv.viewed_at DESC
    ");
    $viewersStmt->execute([':sid' => $statusId]);
    $rawViewers = $viewersStmt->fetchAll(PDO::FETCH_ASSOC);

    $viewers = array_map(function($v) {
        return [
            'viewer_id' => (int)$v['viewer_id'],
            'name' => $v['name'],
            'avatar' => $v['avatar'],
            'role' => $v['role'],
            'title' => $v['title'] ?? '',
            'viewed_at' => StatusHelper::iso($v['viewed_at']),
            'time_ago' => StatusHelper::timeAgo($v['viewed_at']),
        ];
    }, $rawViewers);

    ResponseHelper::success("Viewers retrieved successfully", [
        'status_id' => $statusId,
        'views_count' => count($viewers),
        'viewers' => $viewers,
    ]);
} catch (Exception $e) {
    ResponseHelper::error("Could not fetch viewers: " . $e->getMessage(), 500);
}

