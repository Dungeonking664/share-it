-- ============================================================
-- share-it Datenbank-Schema (MariaDB)
-- Version: 1.0.0
-- Verwendung: mariadb -u <user> -p <dbname> < datenbank.sql
-- ============================================================

SET NAMES utf8mb4;

-- ============================================================
-- 0. schema_version (Versionsverwaltung)
-- ============================================================
CREATE TABLE IF NOT EXISTS schema_version (
    version     VARCHAR(20) PRIMARY KEY,
    applied_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    description TEXT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO schema_version (version, description) VALUES
    ('1.0.0', 'Initiales Schema: users, objects, borrow_requests, ratings, notifications')
ON DUPLICATE KEY UPDATE version = version;

-- ============================================================
-- 1. users
-- ============================================================
CREATE TABLE IF NOT EXISTS users (
    id            INT AUTO_INCREMENT PRIMARY KEY,
    username      VARCHAR(255) NOT NULL UNIQUE,   -- Schulmail
    password_hash VARCHAR(255) NOT NULL,          -- Schulpasswort (gehasht, z. B. bcrypt)
    credits       INT NOT NULL DEFAULT 100,       -- Start-Credits
    created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ============================================================
-- 2. notification_settings
-- ============================================================
CREATE TABLE IF NOT EXISTS notification_settings (
    user_id          INT PRIMARY KEY,
    new_requests     BOOLEAN NOT NULL DEFAULT TRUE,
    request_accepted BOOLEAN NOT NULL DEFAULT TRUE,
    request_received BOOLEAN NOT NULL DEFAULT TRUE,
    return_reminder  BOOLEAN NOT NULL DEFAULT TRUE,
    rating_received  BOOLEAN NOT NULL DEFAULT TRUE,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ============================================================
-- 3. object_categories
-- ============================================================
CREATE TABLE IF NOT EXISTS object_categories (
    id   INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ============================================================
-- 4. objects
-- ============================================================
CREATE TABLE IF NOT EXISTS objects (
    id          INT AUTO_INCREMENT PRIMARY KEY,
    name        VARCHAR(255) NOT NULL,
    category_id INT,
    created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (category_id) REFERENCES object_categories(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ============================================================
-- 5. borrow_requests
-- ============================================================
CREATE TABLE IF NOT EXISTS borrow_requests (
    id              INT AUTO_INCREMENT PRIMARY KEY,
    borrower_id     INT NOT NULL,
    object_id       INT NOT NULL,
    lender_id       INT,
    location        VARCHAR(255) NOT NULL,
    start_time      DATETIME NOT NULL,
    end_time        DATETIME NOT NULL,
    credits_offered INT NOT NULL,
    status          ENUM('open', 'accepted', 'received', 'returned', 'cancelled')
                    NOT NULL DEFAULT 'open',
    received_at     TIMESTAMP NULL DEFAULT NULL,
    returned_at     TIMESTAMP NULL DEFAULT NULL,
    created_at      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (borrower_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (object_id)   REFERENCES objects(id) ON DELETE RESTRICT,
    FOREIGN KEY (lender_id)   REFERENCES users(id) ON DELETE SET NULL,
    CONSTRAINT chk_end_after_start CHECK (end_time > start_time),
    CONSTRAINT chk_credits_positive CHECK (credits_offered >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ============================================================
-- 6. ratings
-- ============================================================
CREATE TABLE IF NOT EXISTS ratings (
    id          INT AUTO_INCREMENT PRIMARY KEY,
    request_id  INT NOT NULL,
    from_user   INT NOT NULL,
    to_user     INT NOT NULL,
    score       SMALLINT NOT NULL CHECK (score BETWEEN 1 AND 5),
    comment     TEXT,
    created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (request_id) REFERENCES borrow_requests(id) ON DELETE CASCADE,
    FOREIGN KEY (from_user)  REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (to_user)    REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT chk_not_self_rating CHECK (from_user <> to_user),
    UNIQUE (request_id, from_user)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ============================================================
-- 7. notifications
-- ============================================================
CREATE TABLE IF NOT EXISTS notifications (
    id         INT AUTO_INCREMENT PRIMARY KEY,
    user_id    INT NOT NULL,
    type       ENUM('new_request', 'request_accepted', 'request_received',
                    'return_reminder', 'rating_received') NOT NULL,
    message    TEXT NOT NULL,
    is_read    BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE INDEX IF NOT EXISTS idx_notifications_user_unread
    ON notifications(user_id, is_read);

-- ============================================================
-- SEED-DATEN: Kategorien + Beispiel-Gegenstaende
-- ============================================================
INSERT INTO object_categories (name) VALUES
    ('Taschenrechner'),
    ('Buecher'),
    ('Sportgeraete'),
    ('Laborbedarf'),
    ('Sonstiges')
ON DUPLICATE KEY UPDATE name = name;

INSERT INTO objects (name, category_id)
SELECT seed.name, c.id
FROM (
    SELECT 'TI-30 Taschenrechner' AS name, 'Taschenrechner' AS category
    UNION ALL SELECT 'Grafikrechner TI-84', 'Taschenrechner'
    UNION ALL SELECT 'Mathematik Buch 5. Klasse', 'Buecher'
) AS seed
JOIN object_categories c ON c.name = seed.category
WHERE NOT EXISTS (SELECT 1 FROM objects o WHERE o.name = seed.name);

-- ============================================================
-- HILFSVIEW: Durchschnittspreis pro Gegenstand
-- ============================================================
CREATE OR REPLACE VIEW v_avg_credits_per_object AS
SELECT
    o.id   AS object_id,
    o.name AS object_name,
    CAST(AVG(br.credits_offered) AS DECIMAL(10,2)) AS avg_credits,
    COUNT(br.id) AS request_count
FROM objects o
LEFT JOIN borrow_requests br
       ON br.object_id = o.id AND br.status = 'returned'
GROUP BY o.id, o.name;