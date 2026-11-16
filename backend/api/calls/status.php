<?php
/**
 * Call Status & Incoming Call Polling API
 * Endpoint: GET /api/calls/status.php?room_id=room_xxx OR /api/calls/status.php?check_incoming=1
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';

ResponseHelper::initCors();

$auth = AuthHelper::requireAuth();
$userId = intval($auth['sub']);

$roomId = trim($_GET['room_id'] ?? '');
$checkIncoming = isset($_GET['check_incoming']) ? true : false;

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database unavailable", 500);
}

try {
    if ($checkIncoming) {
        // Find if someone is currently calling this user (ringing within the last 45 seconds)
        $stmt = $conn->prepare("
            SELECT cs.*, u.name as caller_name, u.avatar as caller_avatar, u.title as caller_title
            FROM call_sessions cs
            JOIN users u ON cs.caller_id = u.id
            WHERE cs.receiver_id = :user_id 
              AND cs.status = 'ringing'
              AND cs.created_at >= (NOW() - INTERVAL 45 SECOND)
            ORDER BY cs.created_at DESC
            LIMIT 1
        ");
        $stmt->execute([':user_id' => $userId]);
        $incoming = $stmt->fetch();

        if ($incoming) {
            $incoming['id'] = intval($incoming['id']);
            $incoming['caller_id'] = intval($incoming['caller_id']);
            $incoming['receiver_id'] = intval($incoming['receiver_id']);
            ResponseHelper::success("Incoming call detected", [
                'has_incoming' => true,
                'call'         => $incoming
            ]);
        } else {
            ResponseHelper::success("No incoming calls", [
                'has_incoming' => false,
                'call'         => null
            ]);
        }
    }

    if (!empty($roomId)) {
        $stmt = $conn->prepare("
            SELECT cs.*, 
                   c.name as caller_name, c.avatar as caller_avatar,
                   r.name as receiver_name, r.avatar as receiver_avatar
            FROM call_sessions cs
            LEFT JOIN users c ON cs.caller_id = c.id
            LEFT JOIN users r ON cs.receiver_id = r.id
            WHERE cs.room_id = :room_id
            LIMIT 1
        ");
        $stmt->execute([':room_id' => $roomId]);
        $call = $stmt->fetch();

        if (!$call) {
            ResponseHelper::error("Call session not found", 404);
        }

        $call['id'] = intval($call['id']);
        $call['caller_id'] = intval($call['caller_id']);
        $call['receiver_id'] = intval($call['receiver_id']);
        $call['duration_seconds'] = intval($call['duration_seconds']);

        // Fetch caller's available minutes / talktime limit
        try {
            $callerUserStmt = $conn->prepare("SELECT available_minutes, wallet_balance FROM users WHERE id = :id LIMIT 1");
            $callerUserStmt->execute([':id' => $call['caller_id']]);
            $callerUserData = $callerUserStmt->fetch();
            $availMins = ($callerUserData && isset($callerUserData['available_minutes'])) ? intval($callerUserData['available_minutes']) : 0;
            $call['available_minutes'] = $availMins;
            $call['max_duration_seconds'] = max(60, $availMins > 0 ? ($availMins * 60) : 60);
        } catch (Exception $e) {
            $call['available_minutes'] = 0;
            $call['max_duration_seconds'] = 60;
        }

        // Check if a moderation report / violation was filed for this call
        try {
            $violationStmt = $conn->prepare("SELECT id, reason, offender_id FROM moderation_reports WHERE room_id = :r ORDER BY id DESC LIMIT 1");
            $violationStmt->execute([':r' => $roomId]);
            $viol = $violationStmt->fetch();
            $call['has_violation'] = (bool)$viol;
            $call['violation_details'] = $viol ? [
                'id'          => intval($viol['id']),
                'reason'      => $viol['reason'],
                'offender_id' => intval($viol['offender_id']),
            ] : null;
        } catch (Exception $e) {
            $call['has_violation'] = false;
            $call['violation_details'] = null;
        }

        ResponseHelper::success("Call status retrieved", ['call' => $call]);
    }

    ResponseHelper::error("room_id or check_incoming parameter required.", 400);

} catch (PDOException $e) {
    ResponseHelper::error("Status check failed: " . $e->getMessage(), 500);
}
