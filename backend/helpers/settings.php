<?php
/**
 * App settings stored in the database (`app_settings` key/value table).
 * Used for Twilio credentials and other server-side configuration.
 */

require_once __DIR__ . '/../config/database.php';

class AppSettings {
    private static $cache = null;

    public static function ensureTable($conn) {
        $conn->exec("
            CREATE TABLE IF NOT EXISTS app_settings (
                setting_key VARCHAR(100) NOT NULL PRIMARY KEY,
                setting_value TEXT NOT NULL,
                updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        ");
    }

    private static function load() {
        if (self::$cache !== null) return;
        self::$cache = [];
        $conn = (new Database())->getConnection();
        if (!$conn) return;
        try {
            self::ensureTable($conn);
            foreach ($conn->query("SELECT setting_key, setting_value FROM app_settings") as $row) {
                self::$cache[$row['setting_key']] = $row['setting_value'];
            }
        } catch (PDOException $e) {
            error_log("AppSettings load failed: " . $e->getMessage());
        }
    }

    public static function get($key, $default = null) {
        self::load();
        return self::$cache[$key] ?? $default;
    }

    public static function set($conn, $key, $value) {
        self::ensureTable($conn);
        $conn->beginTransaction();
        $conn->prepare("DELETE FROM app_settings WHERE setting_key = :k")->execute([':k' => $key]);
        $conn->prepare("INSERT INTO app_settings (setting_key, setting_value) VALUES (:k, :v)")
             ->execute([':k' => $key, ':v' => $value]);
        $conn->commit();
        if (self::$cache !== null) self::$cache[$key] = $value;
    }
}
