<?php
/**
 * Database Configuration & Connection Handler
 * Clarity Consultant Video Calling Platform
 */

class Database {
    private $host;
    private $db_name;
    private $username;
    private $password;
    private $charset;
    private $conn = null;

    public function __construct() {
        // On Hostinger web hosting, MySQL is ALWAYS 'localhost' when executed on the server.
        // We set 'localhost' as default so it connects immediately without timeouts.
        $this->host = getenv('DB_HOST') ?: 'localhost';
        $this->db_name = getenv('DB_NAME') ?: 'u527601478_clarity';
        $this->username = getenv('DB_USER') ?: 'u527601478_clarity';
        $this->password = getenv('DB_PASS') ?: 'Test@102030';
        $this->charset = 'utf8mb4';
    }

    public function getConnection() {
        if ($this->conn !== null) {
            return $this->conn;
        }

        // Always prioritize localhost on Hostinger shared hosting
        $hostsToTry = array_unique([$this->host, 'localhost', '127.0.0.1', 'srv2109.hstgr.io']);
        $options = [
            PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES   => false,
            PDO::ATTR_TIMEOUT            => 2,
        ];

        foreach ($hostsToTry as $candidate) {
            try {
                $dsn = "mysql:host={$candidate};dbname={$this->db_name};charset={$this->charset}";
                $this->conn = new PDO($dsn, $this->username, $this->password, $options);
                $this->host = $candidate;
                return $this->conn;
            } catch (PDOException $e) {
                // Try next host candidate
                continue;
            }
        }

        error_log("Database Connection Error: Could not connect to any host candidates.");
        return null;
    }
}
