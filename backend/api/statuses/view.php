<?php
/**
 * Mark a Status as Viewed
 * Endpoint: POST /api/statuses/view.php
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
$viewerId = (int)$auth['sub'];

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

    // Verify status exists and is active
    $stmt = $conn->prepare("SELECT * FROM statuses WHERE id = :id AND deleted_at IS NULL LIMIT 1");
    $stmt->execute([':id' => $statusId]);
    $status = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$status) {
        ResponseHelper::error("Status not found or already expired.", 404);
    }

    $consultantId = (int)$status['consultant_id'];

    // If viewer is viewing their own status, do not count as separate viewer
    if ($viewerId === $consultantId) {
        ResponseHelper::success("View recorded", ['views_count' => (int)$status['views_count']]);
    }

    $now = StatusHelper::nowUtc();

    // Check if view already recorded
    $checkStmt = $conn->prepare("SELECT id FROM status_views WHERE status_id = :sid AND viewer_id = :vid LIMIT 1");
    $checkStmt->execute([':sid' => $statusId, ':vid' => $viewerId]);
    $alreadyViewed = $checkStmt->fetchColumn();

    if (!$alreadyViewed) {
        // Insert new view
        $insertStmt = $conn->prepare("
            INSERT INTO status_views (status_id, viewer_id, viewed_at)
            VALUES (:sid, :vid, :vat)
        ");
        $insertStmt->execute([':sid' => $statusId, ':vid' => $viewerId, ':vat' => $now]);

        // Increment views_count
        $updateStmt = $conn->prepare("UPDATE statuses SET views_count = views_count + 1 WHERE id = :id");
        $updateStmt->execute([':id' => $statusId]);

        $status['views_count'] = (int)$status['views_count'] + 1;
    }

    ResponseHelper::success("View recorded", ['views_count' => (int)$status['views_count']]);
} catch (Exception $e) {
    ResponseHelper::error("Could not record view: " . $e->getMessage(), 500);
}

