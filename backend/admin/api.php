<?php
/**
 * Clarity Admin Ajax API for Real-time Monitoring & Controls
 * Endpoint: /admin/api.php
 */

header('Content-Type: application/json');
require_once __DIR__ . '/auth_check.php';

if (!isAdminLoggedIn()) {
    http_response_code(401);
    echo json_encode(['success' => false, 'message' => 'Unauthorized. Please log in.']);
    exit;
}

$conn = getAdminDb();
if (!$conn) {
    http_response_code(500);
    echo json_encode(['success' => false, 'message' => 'Database connection failed.']);
    exit;
}

$action = $_GET['action'] ?? $_POST['action'] ?? '';

// -------------------------------------------------------------
// 1. GET: Real-Time Live Stats & Active Calls
// -------------------------------------------------------------
if ($action === 'live_stats') {
    try {
        // Counts
        $totalUsers = (int) $conn->query("SELECT COUNT(*) FROM users")->fetchColumn();
        $onlineUsers = (int) $conn->query("SELECT COUNT(*) FROM users WHERE is_online = 1")->fetchColumn();
        $totalConsultants = (int) $conn->query("SELECT COUNT(*) FROM users WHERE role = 'consultant'")->fetchColumn();
        $totalClients = (int) $conn->query("SELECT COUNT(*) FROM users WHERE role = 'client'")->fetchColumn();

        // Active Calls (Ringing or Accepted right now)
        $activeCallsStmt = $conn->query("
            SELECT cs.*, 
                   c.name as caller_name, c.avatar as caller_avatar, c.role as caller_role,
                   r.name as receiver_name, r.avatar as receiver_avatar, r.role as receiver_role, r.title as receiver_title, r.hourly_rate as receiver_rate
            FROM call_sessions cs
            LEFT JOIN users c ON cs.caller_id = c.id
            LEFT JOIN users r ON cs.receiver_id = r.id
            WHERE cs.status IN ('ringing', 'accepted')
            ORDER BY cs.created_at DESC
        ");
        $activeCalls = $activeCallsStmt->fetchAll();

        // Total Completed Calls & Platform Lifetime Revenue
        $metricsStmt = $conn->query("
            SELECT COUNT(*) as total_calls, 
                   COALESCE(SUM(duration_seconds), 0) as total_seconds,
                   COALESCE(SUM(total_cost), 0) as total_revenue
            FROM call_sessions
        ");
        $metrics = $metricsStmt->fetch();

        // Total In-Call Security Messages Count
        $totalMessages = (int) $conn->query("SELECT COUNT(*) FROM call_messages")->fetchColumn();

        // All Users for the live table
        $usersStmt = $conn->query("
            SELECT id, name, email, role, avatar, title, category, hourly_rate, is_online, device_token, created_at, updated_at
            FROM users
            ORDER BY is_online DESC, updated_at DESC
        ");
        $allUsers = $usersStmt->fetchAll();

        // Recent 15 Call Logs
        $recentCallsStmt = $conn->query("
            SELECT cs.*, 
                   c.name as caller_name, c.avatar as caller_avatar,
                   r.name as receiver_name, r.avatar as receiver_avatar
            FROM call_sessions cs
            LEFT JOIN users c ON cs.caller_id = c.id
            LEFT JOIN users r ON cs.receiver_id = r.id
            ORDER BY cs.created_at DESC
            LIMIT 15
        ");
        $recentCalls = $recentCallsStmt->fetchAll();

        echo json_encode([
            'success' => true,
            'timestamp' => date('Y-m-d H:i:s'),
            'summary' => [
                'total_users'        => $totalUsers,
                'online_users'       => $onlineUsers,
                'total_consultants'  => $totalConsultants,
                'total_clients'      => $totalClients,
                'active_calls_count' => count($activeCalls),
                'lifetime_calls'     => (int) ($metrics['total_calls'] ?? 0),
                'lifetime_minutes'   => round(((int) ($metrics['total_seconds'] ?? 0)) / 60),
                'lifetime_revenue'   => (float) ($metrics['total_revenue'] ?? 0.0),
                'total_messages'     => $totalMessages,
            ],
            'active_calls' => $activeCalls,
            'users'        => $allUsers,
            'recent_calls' => $recentCalls
        ]);
        exit;

    } catch (Exception $e) {
        http_response_code(500);
        echo json_encode(['success' => false, 'message' => $e->getMessage()]);
        exit;
    }
}

// -------------------------------------------------------------
// 2. POST: Toggle User Online Status (Admin Override)
// -------------------------------------------------------------
if ($action === 'toggle_online') {
    $input = json_decode(file_get_contents('php://input'), true) ?: $_POST;
    $userId = (int) ($input['user_id'] ?? 0);
    $status = isset($input['is_online']) ? (int) $input['is_online'] : null;

    if ($userId <= 0 || $status === null) {
        http_response_code(422);
        echo json_encode(['success' => false, 'message' => 'user_id and is_online are required.']);
        exit;
    }

    try {
        $stmt = $conn->prepare("UPDATE users SET is_online = :status, updated_at = NOW() WHERE id = :id");
        $stmt->execute([':status' => $status, ':id' => $userId]);

        echo json_encode([
            'success' => true,
            'message' => 'User status updated to ' . ($status ? 'Online' : 'Offline'),
            'user_id' => $userId,
            'is_online' => $status
        ]);
        exit;
    } catch (Exception $e) {
        http_response_code(500);
        echo json_encode(['success' => false, 'message' => $e->getMessage()]);
        exit;
    }
}

// -------------------------------------------------------------
// 3. POST: Force Terminate / Kill Active Call
// -------------------------------------------------------------
if ($action === 'terminate_call') {
    $input = json_decode(file_get_contents('php://input'), true) ?: $_POST;
    $roomId = trim($input['room_id'] ?? '');

    if (empty($roomId)) {
        http_response_code(422);
        echo json_encode(['success' => false, 'message' => 'room_id is required.']);
        exit;
    }

    try {
        $stmt = $conn->prepare("
            UPDATE call_sessions 
            SET status = 'ended', 
                end_time = NOW(),
                duration_seconds = CASE 
                    WHEN start_time IS NOT NULL THEN TIMESTAMPDIFF(SECOND, start_time, NOW()) 
                    ELSE 0 
                END
            WHERE room_id = :room_id AND status IN ('ringing', 'accepted')
        ");
        $stmt->execute([':room_id' => $roomId]);

        echo json_encode([
            'success' => true,
            'message' => "Call session {$roomId} terminated by Administrator."
        ]);
        exit;
    } catch (Exception $e) {
        http_response_code(500);
        echo json_encode(['success' => false, 'message' => $e->getMessage()]);
        exit;
    }
}

// -------------------------------------------------------------
// 4. POST: Delete / Ban User
// -------------------------------------------------------------
if ($action === 'delete_user') {
    $input = json_decode(file_get_contents('php://input'), true) ?: $_POST;
    $userId = (int) ($input['user_id'] ?? 0);

    if ($userId <= 0) {
        http_response_code(422);
        echo json_encode(['success' => false, 'message' => 'user_id is required.']);
        exit;
    }

    // Protect admin account from accidental deletion
    if ($userId === (int) $_SESSION['admin_user_id']) {
        http_response_code(400);
        echo json_encode(['success' => false, 'message' => 'You cannot delete your own admin account.']);
        exit;
    }

    try {
        $stmt = $conn->prepare("DELETE FROM users WHERE id = :id");
        $stmt->execute([':id' => $userId]);

        echo json_encode([
            'success' => true,
            'message' => "User ID {$userId} deleted from platform."
        ]);
        exit;
    } catch (Exception $e) {
        http_response_code(500);
        echo json_encode(['success' => false, 'message' => $e->getMessage()]);
        exit;
    }
}

// -------------------------------------------------------------
// 5. GET: Security Call Transcripts List (Audio & Video)
// -------------------------------------------------------------
if ($action === 'transcripts') {
    try {
        $search     = trim($_GET['search'] ?? '');
        $typeFilter = trim($_GET['type'] ?? ''); // 'audio', 'video', or '' (all)

        $sql = "
            SELECT 
                cm.room_id,
                COUNT(cm.id) as message_count,
                MAX(cm.created_at) as last_message_at,
                COALESCE(
                    (SELECT cs.call_type FROM call_sessions cs WHERE cs.room_id = cm.room_id LIMIT 1),
                    (SELECT cm2.call_type FROM call_messages cm2 WHERE cm2.room_id = cm.room_id AND cm2.call_type IS NOT NULL LIMIT 1),
                    'audio'
                ) as call_type,
                COALESCE(
                    (SELECT cs.duration_seconds FROM call_sessions cs WHERE cs.room_id = cm.room_id LIMIT 1),
                    0
                ) as duration_seconds,
                COALESCE(
                    (SELECT cs.total_cost FROM call_sessions cs WHERE cs.room_id = cm.room_id LIMIT 1),
                    0.00
                ) as total_cost,
                COALESCE(
                    (SELECT c.name FROM call_sessions cs JOIN users c ON cs.caller_id = c.id WHERE cs.room_id = cm.room_id LIMIT 1),
                    (SELECT cm3.sender_name FROM call_messages cm3 WHERE cm3.room_id = cm.room_id AND cm3.sender_role = 'client' LIMIT 1),
                    'Client'
                ) as caller_name,
                COALESCE(
                    (SELECT r.name FROM call_sessions cs JOIN users r ON cs.receiver_id = r.id WHERE cs.room_id = cm.room_id LIMIT 1),
                    (SELECT cm4.sender_name FROM call_messages cm4 WHERE cm4.room_id = cm.room_id AND cm4.sender_role = 'consultant' LIMIT 1),
                    'Consultant Advisor'
                ) as receiver_name,
                (SELECT cm5.message FROM call_messages cm5 WHERE cm5.room_id = cm.room_id ORDER BY cm5.id DESC LIMIT 1) as snippet
            FROM call_messages cm
        ";

        $where = [];
        $params = [];

        if (!empty($search)) {
            $where[] = "(cm.message LIKE :search OR cm.room_id LIKE :search OR cm.sender_name LIKE :search)";
            $params[':search'] = "%{$search}%";
        }

        if (!empty($typeFilter) && in_array($typeFilter, ['audio', 'video'])) {
            $where[] = "(
                (SELECT cs.call_type FROM call_sessions cs WHERE cs.room_id = cm.room_id LIMIT 1) = :typeFilter
                OR (SELECT cm_f.call_type FROM call_messages cm_f WHERE cm_f.room_id = cm.room_id LIMIT 1) = :typeFilter
            )";
            $params[':typeFilter'] = $typeFilter;
        }

        if (!empty($where)) {
            $sql .= " WHERE " . implode(" AND ", $where);
        }

        $sql .= " GROUP BY cm.room_id ORDER BY last_message_at DESC LIMIT 100";

        $stmt = $conn->prepare($sql);
        $stmt->execute($params);
        $transcripts = $stmt->fetchAll();

        foreach ($transcripts as &$t) {
            $t['message_count']    = (int) $t['message_count'];
            $t['duration_seconds'] = (int) $t['duration_seconds'];
            $t['total_cost']       = (float) $t['total_cost'];
            $t['call_type']        = strtolower($t['call_type'] ?? 'audio');
        }

        echo json_encode(['success' => true, 'transcripts' => $transcripts]);
        exit;
    } catch (Exception $e) {
        http_response_code(500);
        echo json_encode(['success' => false, 'message' => $e->getMessage()]);
        exit;
    }
}

// -------------------------------------------------------------
// 6. GET: Single Room Transcript Inspection
// -------------------------------------------------------------
if ($action === 'transcript_detail') {
    $roomId = trim($_GET['room_id'] ?? '');
    if (empty($roomId)) {
        http_response_code(422);
        echo json_encode(['success' => false, 'message' => 'room_id is required.']);
        exit;
    }

    try {
        // Call session info
        $callStmt = $conn->prepare("
            SELECT cs.*,
                   c.name as caller_name, c.avatar as caller_avatar, c.role as caller_role,
                   r.name as receiver_name, r.avatar as receiver_avatar, r.role as receiver_role, r.title as receiver_title
            FROM call_sessions cs
            LEFT JOIN users c ON cs.caller_id = c.id
            LEFT JOIN users r ON cs.receiver_id = r.id
            WHERE cs.room_id = :room_id
            LIMIT 1
        ");
        $callStmt->execute([':room_id' => $roomId]);
        $call = $callStmt->fetch();

        // Messages in strict chronological sequence
        $msgStmt = $conn->prepare("
            SELECT cm.id, cm.room_id, cm.sender_id, cm.sender_name, cm.sender_role, cm.message, cm.created_at,
                   COALESCE(cm.call_type, 'audio') as call_type,
                   u.avatar as sender_avatar, u.role as user_role
            FROM call_messages cm
            LEFT JOIN users u ON cm.sender_id = u.id
            WHERE cm.room_id = :room_id
            ORDER BY cm.created_at ASC, cm.id ASC
        ");
        $msgStmt->execute([':room_id' => $roomId]);
        $messages = $msgStmt->fetchAll();

        // Synthesize metadata if call_sessions entry was missing
        if (!$call && count($messages) > 0) {
            $firstMsg = $messages[0];
            $clientName = 'Client';
            $consultantName = 'Consultant Advisor';
            foreach ($messages as $m) {
                if ($m['sender_role'] === 'client' && !empty($m['sender_name'])) $clientName = $m['sender_name'];
                if ($m['sender_role'] === 'consultant' && !empty($m['sender_name'])) $consultantName = $m['sender_name'];
            }
            $call = [
                'room_id'          => $roomId,
                'call_type'        => $firstMsg['call_type'] ?? 'audio',
                'status'           => 'completed',
                'duration_seconds' => 0,
                'total_cost'       => 0.00,
                'caller_name'      => $clientName,
                'caller_role'      => 'client',
                'receiver_name'    => $consultantName,
                'receiver_role'    => 'consultant',
                'start_time'       => $firstMsg['created_at'],
                'end_time'         => end($messages)['created_at'],
            ];
        }

        echo json_encode([
            'success'  => true,
            'call'     => $call,
            'messages' => $messages,
            'count'    => count($messages),
        ]);
        exit;
    } catch (Exception $e) {
        http_response_code(500);
        echo json_encode(['success' => false, 'message' => $e->getMessage()]);
        exit;
    }
}

http_response_code(400);
echo json_encode(['success' => false, 'message' => 'Unknown action.']);
exit;
