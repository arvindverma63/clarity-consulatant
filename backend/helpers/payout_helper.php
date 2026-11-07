<?php
/**
 * Consultant earnings and payout requests.
 * Earned   = sum(total_cost) of ended calls the consultant received.
 * Reserved = pending + paid payout requests.
 * Available = Earned - Reserved.
 */

class PayoutHelper {
    const MIN_AMOUNT = 100; // ₹

    public static function ensureSchema($conn, $driver) {
        if ($driver === 'sqlite') {
            $conn->exec("CREATE TABLE IF NOT EXISTS payout_requests (
                id INTEGER PRIMARY KEY AUTOINCREMENT, consultant_id INTEGER NOT NULL,
                amount_inr REAL NOT NULL, method TEXT NOT NULL, account_details TEXT NOT NULL,
                status TEXT NOT NULL DEFAULT 'pending', admin_note TEXT,
                created_at TEXT NOT NULL, updated_at TEXT)");
            return;
        }
        $conn->exec("CREATE TABLE IF NOT EXISTS `payout_requests` (
            `id` INT AUTO_INCREMENT PRIMARY KEY, `consultant_id` INT NOT NULL,
            `amount_inr` DECIMAL(10,2) NOT NULL, `method` VARCHAR(20) NOT NULL, `account_details` VARCHAR(255) NOT NULL,
            `status` ENUM('pending','paid','rejected') NOT NULL DEFAULT 'pending', `admin_note` VARCHAR(255) NULL,
            `created_at` DATETIME NOT NULL, `updated_at` DATETIME NULL,
            INDEX `idx_payout_consultant` (`consultant_id`), INDEX `idx_payout_status` (`status`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");
    }

    /** @return array{earned: float, pending: float, paid: float, available: float, calls: int, seconds: int} */
    public static function balance($conn, $consultantId) {
        $e = $conn->prepare("SELECT COALESCE(SUM(total_cost), 0) AS earned, COUNT(*) AS calls, COALESCE(SUM(duration_seconds), 0) AS secs
                             FROM call_sessions WHERE receiver_id = :id AND status = 'ended' AND duration_seconds > 0");
        $e->execute([':id' => $consultantId]);
        $row = $e->fetch();

        $p = $conn->prepare("SELECT status, COALESCE(SUM(amount_inr), 0) AS total FROM payout_requests
                             WHERE consultant_id = :id AND status IN ('pending','paid') GROUP BY status");
        $p->execute([':id' => $consultantId]);
        $pending = 0.0;
        $paid = 0.0;
        foreach ($p->fetchAll() as $r) {
            if ($r['status'] === 'pending') $pending = floatval($r['total']);
            if ($r['status'] === 'paid') $paid = floatval($r['total']);
        }

        $earned = round(floatval($row['earned']), 2);
        return [
            'earned'    => $earned,
            'pending'   => round($pending, 2),
            'paid'      => round($paid, 2),
            'available' => max(0, round($earned - $pending - $paid, 2)),
            'calls'     => intval($row['calls']),
            'seconds'   => intval($row['secs']),
        ];
    }

    public static function toApi($r) {
        return [
            'id'              => intval($r['id']),
            'amount_inr'      => floatval($r['amount_inr']),
            'method'          => $r['method'],
            'account_details' => $r['account_details'],
            'status'          => $r['status'],
            'admin_note'      => $r['admin_note'],
            'created_at'      => $r['created_at'] ? str_replace(' ', 'T', substr($r['created_at'], 0, 19)) . 'Z' : null,
        ];
    }
}
