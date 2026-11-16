<?php
/**
 * Wallet packages + Razorpay helpers.
 * Prices always come from here (server side), never from the app.
 */

require_once __DIR__ . '/settings.php';
require_once __DIR__ . '/response.php';

class WalletHelper {
    public static function defaultPackages() {
        return [
            ['id' => 'pack_15',  'minutes' => 15,  'price_inr' => 199, 'title' => 'Starter Pack',      'discount' => 'Good for a single consultation', 'is_popular' => false],
            ['id' => 'pack_30',  'minutes' => 30,  'price_inr' => 349, 'title' => 'Standard Pack',     'discount' => 'Save 15%',                        'is_popular' => true],
            ['id' => 'pack_60',  'minutes' => 60,  'price_inr' => 599, 'title' => 'Professional Pack', 'discount' => 'Save 25%',                        'is_popular' => false],
            ['id' => 'pack_120', 'minutes' => 120, 'price_inr' => 999, 'title' => 'Executive Pack',    'discount' => 'Save 40%',                        'is_popular' => false],
        ];
    }

    public static function packages() {
        $raw = AppSettings::get('wallet_packages_json');
        if ($raw) {
            $decoded = json_decode($raw, true);
            if (is_array($decoded) && !empty($decoded)) {
                $clean = [];
                foreach ($decoded as $p) {
                    if (empty($p['id']) || empty($p['minutes']) || empty($p['price_inr'])) continue;
                    $clean[] = [
                        'id'         => (string)$p['id'],
                        'minutes'    => intval($p['minutes']),
                        'price_inr'  => floatval($p['price_inr']),
                        'title'      => (string)($p['title'] ?? ($p['minutes'] . ' Minutes')),
                        'discount'   => !empty($p['discount']) ? (string)$p['discount'] : null,
                        'is_popular' => !empty($p['is_popular']),
                    ];
                }
                if (!empty($clean)) return $clean;
            }
        }
        return self::defaultPackages();
    }

    public static function savePackages($conn, array $packages) {
        $clean = [];
        foreach ($packages as $p) {
            if (empty($p['id']) || empty($p['minutes']) || empty($p['price_inr'])) continue;
            $clean[] = [
                'id'         => (string)$p['id'],
                'minutes'    => intval($p['minutes']),
                'price_inr'  => floatval($p['price_inr']),
                'title'      => (string)($p['title'] ?? ($p['minutes'] . ' Minutes')),
                'discount'   => !empty($p['discount']) ? (string)$p['discount'] : null,
                'is_popular' => !empty($p['is_popular']),
            ];
        }
        AppSettings::set($conn, 'wallet_packages_json', json_encode($clean, JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES));
        return $clean;
    }

    public static function findPackage($id) {
        foreach (self::packages() as $p) {
            if ($p['id'] === $id) return $p;
        }
        return null;
    }

    /** Creates wallet columns, wallet_transactions and wallet_orders if missing. */
    public static function ensureSchema($conn, $driver) {
        if ($driver === 'sqlite') {
            @$conn->exec("ALTER TABLE users ADD COLUMN wallet_balance REAL DEFAULT 0");
            @$conn->exec("ALTER TABLE users ADD COLUMN available_minutes INTEGER DEFAULT 0");
            $conn->exec("CREATE TABLE IF NOT EXISTS wallet_transactions (
                id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL, type TEXT NOT NULL,
                amount_inr REAL NOT NULL, minutes_added INTEGER NOT NULL DEFAULT 0, description TEXT NOT NULL,
                created_at DATETIME DEFAULT CURRENT_TIMESTAMP)");
            $conn->exec("CREATE TABLE IF NOT EXISTS wallet_orders (
                id INTEGER PRIMARY KEY AUTOINCREMENT, razorpay_order_id TEXT NOT NULL UNIQUE, user_id INTEGER NOT NULL,
                package_id TEXT NOT NULL, minutes INTEGER NOT NULL, amount_inr REAL NOT NULL,
                status TEXT NOT NULL DEFAULT 'created', razorpay_payment_id TEXT,
                created_at DATETIME DEFAULT CURRENT_TIMESTAMP, paid_at DATETIME)");
            return;
        }
        try {
            @$conn->exec("ALTER TABLE users ADD COLUMN wallet_balance DECIMAL(10,2) NOT NULL DEFAULT 0");
        } catch (Exception $e) {}
        try {
            @$conn->exec("ALTER TABLE users ADD COLUMN available_minutes INT NOT NULL DEFAULT 0");
        } catch (Exception $e) {}
        $conn->exec("CREATE TABLE IF NOT EXISTS `wallet_transactions` (
            `id` INT AUTO_INCREMENT PRIMARY KEY, `user_id` INT NOT NULL, `type` ENUM('credit','debit') NOT NULL,
            `amount_inr` DECIMAL(10,2) NOT NULL, `minutes_added` INT NOT NULL DEFAULT 0, `description` VARCHAR(255) NOT NULL,
            `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP, INDEX `idx_user` (`user_id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");
        $conn->exec("CREATE TABLE IF NOT EXISTS `wallet_orders` (
            `id` INT AUTO_INCREMENT PRIMARY KEY, `razorpay_order_id` VARCHAR(64) NOT NULL UNIQUE, `user_id` INT NOT NULL,
            `package_id` VARCHAR(32) NOT NULL, `minutes` INT NOT NULL, `amount_inr` DECIMAL(10,2) NOT NULL,
            `status` ENUM('created','paid','failed') NOT NULL DEFAULT 'created', `razorpay_payment_id` VARCHAR(64) NULL,
            `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP, `paid_at` DATETIME NULL, INDEX `idx_order_user` (`user_id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");

        // Ensure guest users have 0 free minutes and 0 balance
        try {
            $conn->exec("UPDATE users SET available_minutes = 0, wallet_balance = 0.00 WHERE email LIKE '%@guest.clarity.app'");
        } catch (Exception $e) {}
    }

    public static function razorpayKeys() {
        $id = AppSettings::get('razorpay_key_id');
        $secret = AppSettings::get('razorpay_key_secret');
        if (!$id || !$secret) {
            ResponseHelper::error("Payments are not configured. Add Razorpay keys in Admin → Settings.", 500);
        }
        return [$id, $secret];
    }

    /** POST to the Razorpay REST API. Returns [httpStatus, decodedBody]. */
    public static function razorpayPost($path, array $body) {
        list($id, $secret) = self::razorpayKeys();
        $ch = curl_init("https://api.razorpay.com/v1/{$path}");
        curl_setopt_array($ch, [
            CURLOPT_POST           => true,
            CURLOPT_POSTFIELDS     => json_encode($body),
            CURLOPT_HTTPHEADER     => ['Content-Type: application/json'],
            CURLOPT_USERPWD        => "{$id}:{$secret}",
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_TIMEOUT        => 20,
        ]);
        $res = curl_exec($ch);
        $status = curl_getinfo($ch, CURLINFO_HTTP_CODE);
        $err = curl_error($ch);
        curl_close($ch);
        if ($res === false) {
            ResponseHelper::error("Could not reach payment gateway: {$err}", 502);
        }
        return [$status, json_decode($res, true) ?: []];
    }
}
