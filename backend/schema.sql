-- ==============================================================
-- Clarity Consultant & Video Calling Platform Database Schema
-- Database: u527601478_clarity
-- ==============================================================

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- 1. Users Table (Clients and Consultants)
CREATE TABLE IF NOT EXISTS `users` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `name` VARCHAR(100) NOT NULL,
  `email` VARCHAR(150) NOT NULL UNIQUE,
  `password_hash` VARCHAR(255) NOT NULL,
  `role` ENUM('client', 'consultant', 'admin') NOT NULL DEFAULT 'client',
  `avatar` VARCHAR(255) NULL,
  `title` VARCHAR(120) NULL,
  `category` VARCHAR(60) NULL,
  `bio` TEXT NULL,
  `hourly_rate` DECIMAL(10,2) NOT NULL DEFAULT 50.00,
  `rating` DECIMAL(3,2) NOT NULL DEFAULT 5.00,
  `reviews_count` INT NOT NULL DEFAULT 0,
  `is_online` TINYINT(1) NOT NULL DEFAULT 1,
  `device_token` VARCHAR(255) NULL,
  `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 2. Call Sessions / Rooms
CREATE TABLE IF NOT EXISTS `call_sessions` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `room_id` VARCHAR(100) NOT NULL UNIQUE,
  `caller_id` INT NOT NULL,
  `receiver_id` INT NOT NULL,
  `call_type` ENUM('video', 'audio') NOT NULL DEFAULT 'video',
  `status` ENUM('pending', 'ringing', 'accepted', 'rejected', 'ended', 'missed') NOT NULL DEFAULT 'pending',
  `start_time` DATETIME NULL,
  `end_time` DATETIME NULL,
  `duration_seconds` INT NOT NULL DEFAULT 0,
  `total_cost` DECIMAL(10,2) NOT NULL DEFAULT 0.00,
  `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX `idx_room` (`room_id`),
  INDEX `idx_caller` (`caller_id`),
  INDEX `idx_receiver` (`receiver_id`),
  CONSTRAINT `fk_calls_caller` FOREIGN KEY (`caller_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_calls_receiver` FOREIGN KEY (`receiver_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 3. WebRTC Signaling Data (Offer, Answer, ICE Candidates)
CREATE TABLE IF NOT EXISTS `call_signals` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `room_id` VARCHAR(100) NOT NULL,
  `sender_id` INT NOT NULL,
  `receiver_id` INT NOT NULL,
  `type` ENUM('offer', 'answer', 'candidate', 'hangup') NOT NULL,
  `payload` LONGTEXT NOT NULL,
  `is_consumed` TINYINT(1) NOT NULL DEFAULT 0,
  `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  INDEX `idx_signal_room` (`room_id`),
  INDEX `idx_signal_receiver` (`receiver_id`),
  INDEX `idx_consumed` (`is_consumed`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 4. Reviews & Ratings
CREATE TABLE IF NOT EXISTS `reviews` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `consultant_id` INT NOT NULL,
  `client_id` INT NOT NULL,
  `call_id` INT NULL,
  `rating` INT NOT NULL CHECK (`rating` BETWEEN 1 AND 5),
  `comment` TEXT NULL,
  `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT `fk_reviews_consultant` FOREIGN KEY (`consultant_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_reviews_client` FOREIGN KEY (`client_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 5. In-Call Security Messages & Conversation Transcripts
CREATE TABLE IF NOT EXISTS `call_messages` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `room_id` VARCHAR(100) NOT NULL,
  `sender_id` INT NOT NULL,
  `sender_name` VARCHAR(100) NULL,
  `sender_role` ENUM('client', 'consultant', 'system') NOT NULL DEFAULT 'client',
  `message` TEXT NOT NULL,
  `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  INDEX `idx_msg_room` (`room_id`),
  INDEX `idx_msg_sender` (`sender_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 6. Status Updates (WhatsApp-style 24-hour expiring status for consultants)
CREATE TABLE IF NOT EXISTS `statuses` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `consultant_id` INT NOT NULL,
  `media_type` VARCHAR(20) NOT NULL DEFAULT 'image',
  `media_url` VARCHAR(500) NULL,
  `caption` TEXT NULL,
  `bg_color` VARCHAR(20) NULL DEFAULT '#075E54',
  `font_style` VARCHAR(50) NULL DEFAULT 'default',
  `views_count` INT NOT NULL DEFAULT 0,
  `created_at` DATETIME NOT NULL,
  `expires_at` DATETIME NOT NULL,
  `deleted_at` DATETIME NULL,
  INDEX `idx_statuses_consultant` (`consultant_id`, `expires_at`),
  INDEX `idx_statuses_active` (`expires_at`, `deleted_at`),
  CONSTRAINT `fk_statuses_consultant` FOREIGN KEY (`consultant_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `status_views` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `status_id` INT NOT NULL,
  `viewer_id` INT NOT NULL,
  `viewed_at` DATETIME NOT NULL,
  UNIQUE KEY `uk_status_viewer` (`status_id`, `viewer_id`),
  INDEX `idx_status_views_status` (`status_id`),
  CONSTRAINT `fk_status_views_status` FOREIGN KEY (`status_id`) REFERENCES `statuses` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_status_views_viewer` FOREIGN KEY (`viewer_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 7. Chat Conversations & Messages (with Request & Approval Workflow)
CREATE TABLE IF NOT EXISTS `chat_conversations` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `client_id` INT NOT NULL,
  `consultant_id` INT NOT NULL,
  `last_message` TEXT NULL,
  `last_sender_id` INT NULL,
  `last_message_at` DATETIME NULL,
  `client_unread` INT NOT NULL DEFAULT 0,
  `consultant_unread` INT NOT NULL DEFAULT 0,
  `client_blocked` TINYINT(1) NOT NULL DEFAULT 0,
  `consultant_blocked` TINYINT(1) NOT NULL DEFAULT 0,
  `request_status` ENUM('none', 'pending', 'accepted', 'declined') NOT NULL DEFAULT 'accepted',
  `requested_by` INT NULL,
  `requested_at` DATETIME NULL,
  `responded_at` DATETIME NULL,
  `created_at` DATETIME NOT NULL,
  UNIQUE KEY `uq_chat_pair` (`client_id`, `consultant_id`),
  INDEX `idx_chat_consultant` (`consultant_id`),
  CONSTRAINT `fk_conv_client` FOREIGN KEY (`client_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_conv_consultant` FOREIGN KEY (`consultant_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `chat_messages` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `conversation_id` INT NOT NULL,
  `sender_id` INT NOT NULL,
  `body` TEXT NOT NULL,
  `image_url` VARCHAR(500) NULL,
  `image_w` INT NULL,
  `image_h` INT NULL,
  `deleted_at` DATETIME NULL,
  `hidden_client` TINYINT(1) NOT NULL DEFAULT 0,
  `hidden_consultant` TINYINT(1) NOT NULL DEFAULT 0,
  `created_at` DATETIME NOT NULL,
  INDEX `idx_chat_msg_conv` (`conversation_id`, `id`),
  CONSTRAINT `fk_msg_conv` FOREIGN KEY (`conversation_id`) REFERENCES `chat_conversations` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_msg_sender` FOREIGN KEY (`sender_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ==============================================================
-- Seed Sample Data
-- Password for all seed accounts is: password123 (bcrypt hashed)
-- ==============================================================

INSERT IGNORE INTO `users` (`id`, `name`, `email`, `password_hash`, `role`, `avatar`, `title`, `category`, `bio`, `hourly_rate`, `rating`, `reviews_count`, `is_online`) VALUES
(1, 'Dr. Sarah Jenkins', 'sarah.jenkins@clarity.com', '$2y$10$d5ak8mxuV.AmOHZT6W3LIOlO3Ky2TnGv6ozXu6eMQ1cxwPa7pTXpa', 'consultant', 'https://images.unsplash.com/photo-1559839734-2b71ea197ec2?auto=format&fit=crop&w=400&q=80', 'Senior Healthcare & Wellness Advisor', 'Healthcare', 'Over 14 years of clinical experience specializing in preventive medicine, mental wellness, and telemedicine consultation.', 95.00, 4.95, 128, 1),

(2, 'Alex Rivera', 'alex.rivera@clarity.com', '$2y$10$d5ak8mxuV.AmOHZT6W3LIOlO3Ky2TnGv6ozXu6eMQ1cxwPa7pTXpa', 'consultant', 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=400&q=80', 'Principal Cloud & AI Architect', 'Technology', 'Ex-Google Staff Engineer. Advising startups and enterprises on scalable cloud infrastructure, LLM integrations, and microservices.', 120.00, 4.98, 214, 1),

(3, 'Marcus Vance', 'marcus.vance@clarity.com', '$2y$10$d5ak8mxuV.AmOHZT6W3LIOlO3Ky2TnGv6ozXu6eMQ1cxwPa7pTXpa', 'consultant', 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&w=400&q=80', 'Corporate Attorney & IP Specialist', 'Legal', 'Advising tech founders on corporate structuring, seed/Series A investment terms, patent protection, and international IP law.', 150.00, 4.88, 89, 1),

(4, 'Elena Rostova', 'elena.rostova@clarity.com', '$2y$10$d5ak8mxuV.AmOHZT6W3LIOlO3Ky2TnGv6ozXu6eMQ1cxwPa7pTXpa', 'consultant', 'https://images.unsplash.com/photo-1573496359142-b8d87734a5a2?auto=format&fit=crop&w=400&q=80', 'Venture Strategist & Financial Analyst', 'Finance', 'Helped 30+ ventures raise over $80M in aggregate capital. Specializes in financial modeling, unit economics, and pitch deck audits.', 110.00, 4.92, 160, 1),

(5, 'David Kim', 'david.kim@clarity.com', '$2y$10$d5ak8mxuV.AmOHZT6W3LIOlO3Ky2TnGv6ozXu6eMQ1cxwPa7pTXpa', 'consultant', 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?auto=format&fit=crop&w=400&q=80', 'Executive Career & Leadership Coach', 'Career', 'Certified ICF Master Coach working with high-growth startup leaders, executives, and managers navigating career inflection points.', 80.00, 4.85, 75, 1),

(6, 'Demo Client', 'client@clarity.com', '$2y$10$d5ak8mxuV.AmOHZT6W3LIOlO3Ky2TnGv6ozXu6eMQ1cxwPa7pTXpa', 'client', 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?auto=format&fit=crop&w=400&q=80', 'Tech Founder & Client', 'General', 'Looking for expert consultation on cloud architecture and legal setup.', 0.00, 5.00, 0, 1);

SET FOREIGN_KEY_CHECKS = 1;

-- App Settings (server-side config such as Twilio OTP credentials)
CREATE TABLE IF NOT EXISTS `app_settings` (
  `setting_key` VARCHAR(100) NOT NULL PRIMARY KEY,
  `setting_value` TEXT NOT NULL,
  `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
