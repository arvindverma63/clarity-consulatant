<?php
/**
 * Get Active Statuses (within 24 hours)
 * Endpoint: GET /api/statuses/index.php
 * Returns:
 *  - my_statuses: Current user's active statuses (if consultant)
 *  - recent_statuses: Other consultants' active statuses grouped by consultant
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/status_helper.php';

ResponseHelper::initCors();
if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    ResponseHelper::error("Method Not Allowed. Use GET.", 405);
}

// Viewer ID if signed in
$token = AuthHelper::getBearerToken();
$payload = $token ? AuthHelper::validateToken($token) : null;
$viewerId = $payload ? (int)$payload['sub'] : null;

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    StatusHelper::ensureSchema($conn, $db->getDriver());

    $now = StatusHelper::nowUtc();

    // Query active statuses within 24 hours (expires_at > now and deleted_at IS NULL)
    // Joined with consultant details and whether viewer has viewed it
    $sql = "
        SELECT 
            s.*,
            u.name AS consultant_name,
            u.avatar AS consultant_avatar,
            u.title AS consultant_title,
            u.is_online AS consultant_is_online,
            " . ($viewerId ? "(SELECT COUNT(*) FROM status_views sv WHERE sv.status_id = s.id AND sv.viewer_id = :viewerId) AS has_viewed" : "0 AS has_viewed") . "
        FROM statuses s
        JOIN users u ON u.id = s.consultant_id
        WHERE s.expires_at > :now AND s.deleted_at IS NULL
        ORDER BY s.consultant_id ASC, s.created_at ASC
    ";

    $stmt = $conn->prepare($sql);
    $params = [':now' => $now];
    if ($viewerId) {
        $params[':viewerId'] = $viewerId;
    }
    $stmt->execute($params);
    $rows = $stmt->fetchAll(PDO::FETCH_ASSOC);

    $myStatuses = [];
    $groupedOtherStatuses = [];

    foreach ($rows as $row) {
        $consultantId = (int)$row['consultant_id'];
        $item = StatusHelper::formatStatusItem($row, $viewerId);
        $item['consultant_name'] = $row['consultant_name'];
        $item['consultant_avatar'] = $row['consultant_avatar'];
        $item['consultant_title'] = $row['consultant_title'];
        $item['consultant_is_online'] = (int)($row['consultant_is_online'] ?? 0) === 1;

        if ($viewerId && $consultantId === $viewerId) {
            // For my own statuses, also fetch latest viewers summary
            $viewersStmt = $conn->prepare("
                SELECT sv.viewer_id, sv.viewed_at, u.name, u.avatar, u.role
                FROM status_views sv
                JOIN users u ON u.id = sv.viewer_id
                WHERE sv.status_id = :sid
                ORDER BY sv.viewed_at DESC
                LIMIT 5
            ");
            $viewersStmt->execute([':sid' => $item['id']]);
            $item['recent_viewers'] = array_map(function($v) {
                return [
                    'viewer_id' => (int)$v['viewer_id'],
                    'name' => $v['name'],
                    'avatar' => $v['avatar'],
                    'role' => $v['role'],
                    'viewed_at' => StatusHelper::iso($v['viewed_at']),
                    'time_ago' => StatusHelper::timeAgo($v['viewed_at']),
                ];
            }, $viewersStmt->fetchAll(PDO::FETCH_ASSOC));

            $myStatuses[] = $item;
        } else {
            if (!isset($groupedOtherStatuses[$consultantId])) {
                $groupedOtherStatuses[$consultantId] = [
                    'consultant' => [
                        'id' => $consultantId,
                        'name' => $row['consultant_name'],
                        'avatar' => $row['consultant_avatar'],
                        'title' => $row['consultant_title'],
                        'is_online' => (int)($row['consultant_is_online'] ?? 0) === 1,
                    ],
                    'statuses' => [],
                    'has_unseen' => false,
                    'latest_created_at' => $item['created_at'],
                ];
            }
            if (!$item['has_viewed']) {
                $groupedOtherStatuses[$consultantId]['has_unseen'] = true;
            }
            $groupedOtherStatuses[$consultantId]['latest_created_at'] = $item['created_at'];
            $groupedOtherStatuses[$consultantId]['statuses'][] = $item;
        }
    }

    // Sort consultant status groups: unseen statuses first, then by latest_created_at desc
    $recentList = array_values($groupedOtherStatuses);
    usort($recentList, function($a, $b) {
        if ($a['has_unseen'] !== $b['has_unseen']) {
            return $a['has_unseen'] ? -1 : 1;
        }
        return strcmp($b['latest_created_at'], $a['latest_created_at']);
    });

    ResponseHelper::success("Statuses retrieved successfully", [
        'my_statuses' => $myStatuses,
        'recent_statuses' => $recentList,
        'total_active' => count($rows),
    ]);
} catch (Exception $e) {
    ResponseHelper::error("Could not fetch statuses: " . $e->getMessage(), 500);
}

