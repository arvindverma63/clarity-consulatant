<?php
/**
 * Delete a Status Update
 * Endpoint: POST /api/statuses/delete.php
 * Body: { "status_id": 123 }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/status_helper.php';

ResponseHelper::initCors();
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$auth = AuthHelper::requireAuth();
$userId = (int)$auth['sub'];

$input = ResponseHelper::getJsonInput();
$statusId = (int)($input['status_id'] ?? 0);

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
        ResponseHelper::error("Status not found or already deleted.", 404);
    }

    if ((int)$status['consultant_id'] !== $userId) {
        ResponseHelper::error("You can only delete your own status updates.", 403);
    }

    $now = StatusHelper::nowUtc();
    $delStmt = $conn->prepare("UPDATE statuses SET deleted_at = :del WHERE id = :id");
    $delStmt->execute([':del' => $now, ':id' => $statusId]);

    ResponseHelper::success("Status removed successfully", ['status_id' => $statusId]);
} catch (Exception $e) {
    ResponseHelper::error("Could not delete status: " . $e->getMessage(), 500);
}

