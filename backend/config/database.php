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
        // Default credentials from user configuration
        // In Hostinger hosting environment, 'localhost' is often used when script runs on the server,
        // while 'srv2109.hstgr.io' is used for remote connections.
        $this->host = getenv('DB_HOST') ?: 'srv2109.hstgr.io';
        $this->db_name = getenv('DB_NAME') ?: 'u527601478_clarity';
        $this->username = getenv('DB_USER') ?: 'u527601478_clarity';
        $this->password = getenv('DB_PASS') ?: 'Test@102030';
        $this->charset = 'utf8mb4';
    }

    public function getConnection() {
        if ($this->conn !== null) {
            return $this->conn;
        }

        $dsn = "mysql:host={$this->host};dbname={$this->db_name};charset={$this->charset}";
        $options = [
            PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES   => false,
            PDO::ATTR_TIMEOUT            => 5,
        ];

        try {
            $this->conn = new PDO($dsn, $this->username, $this->password, $options);
            return $this->conn;
        } catch (PDOException $e) {
            // If remote connection fails and we are running directly on localhost, attempt fallback to localhost
            if ($this->host !== 'localhost' && $this->host !== '127.0.0.1') {
                try {
                    $localDsn = "mysql:host=localhost;dbname={$this->db_name};charset={$this->charset}";
                    $this->conn = new PDO($localDsn, $this->username, $this->password, $options);
                    return $this->conn;
                } catch (PDOException $e2) {
                    // Return null or rethrow
                }
            }

            error_log("Database Connection Error: " . $e->getMessage());
            return null;
        }
    }
}
