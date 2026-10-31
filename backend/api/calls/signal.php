<?php
/**
 * WebRTC Signaling API
 * Endpoint:
 *   POST /api/calls/signal.php  (Send offer, answer, or ICE candidate)
 *   GET  /api/calls/signal.php?room_id=room_xxx (Poll new signals for current user)
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';

ResponseHelper::initCors();

$auth = AuthHelper::requireAuth();
$userId = intval($auth['sub']);

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database unavailable", 500);
}

$method = $_SERVER['REQUEST_METHOD'];

if ($method === 'POST') {
    $input = ResponseHelper::getJsonInput();
    $roomId     = trim($input['room_id'] ?? '');
    $receiverId = intval($input['receiver_id'] ?? 0);
    $type       = trim($input['type'] ?? ''); // offer, answer, candidate, hangup
    $payload    = is_array($input['payload'] ?? null) ? json_encode($input['payload']) : trim($input['payload'] ?? '');

    if (empty($roomId) || empty($type) || empty($payload) || $receiverId <= 0) {
        ResponseHelper::error("room_id, receiver_id, type, and payload are required.", 422);
    }

    try {
        $stmt = $conn->prepare("
            INSERT INTO call_signals (room_id, sender_id, receiver_id, type, payload)
            VALUES (:room_id, :sender_id, :receiver_id, :type, :payload)
        ");
        $stmt->execute([
            ':room_id'     => $roomId,
            ':sender_id'   => $userId,
            ':receiver_id' => $receiverId,
            ':type'        => $type,
            ':payload'     => $payload
        ]);

        ResponseHelper::success("Signal dispatched successfully", [
            'signal_id' => intval($conn->lastInsertId())
        ]);
    } catch (PDOException $e) {
        ResponseHelper::error("Signal dispatch failed: " . $e->getMessage(), 500);
    }

} else if ($method === 'GET') {
    $roomId = trim($_GET['room_id'] ?? '');

    if (empty($roomId)) {
        ResponseHelper::error("room_id is required.", 400);
    }

    try {
        // Fetch unconsumed signals meant for this user
        $stmt = $conn->prepare("
            SELECT id, room_id, sender_id, receiver_id, type, payload, created_at
            FROM call_signals
            WHERE room_id = :room_id AND receiver_id = :receiver_id AND is_consumed = 0
            ORDER BY id ASC
        ");
        $stmt->execute([
            ':room_id'     => $roomId,
            ':receiver_id' => $userId
        ]);
        $signals = $stmt->fetchAll();

        if (!empty($signals)) {
            $ids = array_column($signals, 'id');
            $inClause = implode(',', array_map('intval', $ids));
            $conn->exec("UPDATE call_signals SET is_consumed = 1 WHERE id IN ($inClause)");

            foreach ($signals as &$sig) {
                $sig['id'] = intval($sig['id']);
                $sig['sender_id'] = intval($sig['sender_id']);
                $sig['receiver_id'] = intval($sig['receiver_id']);
                $decoded = json_decode($sig['payload'], true);
                if (json_last_error() === JSON_ERROR_NONE) {
                    $sig['payload'] = $decoded;
                }
            }
        }

        ResponseHelper::success("Signals retrieved", ['signals' => $signals]);
    } catch (PDOException $e) {
        ResponseHelper::error("Signal fetch failed: " . $e->getMessage(), 500);
    }
} else {
    ResponseHelper::error("Method not supported", 405);
}
