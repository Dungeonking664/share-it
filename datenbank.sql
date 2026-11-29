-- ============================================================
-- share-it Datenbank-Schema (PostgreSQL)
-- Version: 1.0.0
-- Verwendung: psql -U <user> -d <dbname> -f datenbank.sql
-- ============================================================

-- Erweiterungen (optional)
-- CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================================
-- 0. schema_version (Versionsverwaltung)
-- ============================================================
CREATE TABLE IF NOT EXISTS schema_version (
    version    VARCHAR(20) PRIMARY KEY,
    applied_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    description TEXT
);

INSERT INTO schema_version (version, description) VALUES
    ('1.0.0', 'Initiales Schema: users, objects, borrow_requests, ratings, notifications')
ON CONFLICT (version) DO NOTHING;

-- ============================================================
-- 1. users
-- ============================================================
CREATE TABLE IF NOT EXISTS users (
    id            SERIAL PRIMARY KEY,
    username      VARCHAR(255) NOT NULL UNIQUE,   -- Schulmail
    password_hash VARCHAR(255) NOT NULL,          -- Schulpasswort (gehasht, z. B. bcrypt)
    credits       INTEGER NOT NULL DEFAULT 100,   -- Start-Credits
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================
-- 2. notification_settings
-- ============================================================
CREATE TABLE IF NOT EXISTS notification_settings (
    user_id          INTEGER PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    new_requests     BOOLEAN NOT NULL DEFAULT TRUE,
    request_accepted BOOLEAN NOT NULL DEFAULT TRUE,
    request_received BOOLEAN NOT NULL DEFAULT TRUE,
    return_reminder  BOOLEAN NOT NULL DEFAULT TRUE,
    rating_received  BOOLEAN NOT NULL DEFAULT TRUE
);

-- ============================================================
-- 3. object_categories
-- ============================================================
CREATE TABLE IF NOT EXISTS object_categories (
    id   SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE
);

-- ============================================================
-- 4. objects
-- ============================================================
CREATE TABLE IF NOT EXISTS objects (
    id          SERIAL PRIMARY KEY,
    name        VARCHAR(255) NOT NULL,
    category_id INTEGER REFERENCES object_categories(id) ON DELETE SET NULL,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================
-- 5. borrow_requests
-- ============================================================
DO $$ BEGIN
    CREATE TYPE request_status AS ENUM (
        'open',
        'accepted',
        'received',
        'returned',
        'cancelled'
    );
EXCEPTION
    WHEN duplicate_object THEN NULL;
END $$;

CREATE TABLE IF NOT EXISTS borrow_requests (
    id              SERIAL PRIMARY KEY,
    borrower_id     INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    object_id       INTEGER NOT NULL REFERENCES objects(id) ON DELETE RESTRICT,
    lender_id       INTEGER REFERENCES users(id) ON DELETE SET NULL,
    location        VARCHAR(255) NOT NULL,
    start_time      TIMESTAMPTZ NOT NULL,
    end_time        TIMESTAMPTZ NOT NULL,
    credits_offered INTEGER NOT NULL,
    status          request_status NOT NULL DEFAULT 'open',
    received_at     TIMESTAMPTZ,
    returned_at     TIMESTAMPTZ,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_end_after_start CHECK (end_time > start_time),
    CONSTRAINT chk_credits_positive CHECK (credits_offered >= 0)
);

-- ============================================================
-- 6. ratings
-- ============================================================
CREATE TABLE IF NOT EXISTS ratings (
    id          SERIAL PRIMARY KEY,
    request_id  INTEGER NOT NULL REFERENCES borrow_requests(id) ON DELETE CASCADE,
    from_user   INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    to_user     INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    score       SMALLINT NOT NULL CHECK (score BETWEEN 1 AND 5),
    comment     TEXT,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_not_self_rating CHECK (from_user <> to_user),
    UNIQUE (request_id, from_user)
);

-- ============================================================
-- 7. notifications
-- ============================================================
DO $$ BEGIN
    CREATE TYPE notification_type AS ENUM (
        'new_request',
        'request_accepted',
        'request_received',
        'return_reminder',
        'rating_received'
    );
EXCEPTION
    WHEN duplicate_object THEN NULL;
END $$;

CREATE TABLE IF NOT EXISTS notifications (
    id         SERIAL PRIMARY KEY,
    user_id    INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    type       notification_type NOT NULL,
    message    TEXT NOT NULL,
    is_read    BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_notifications_user_unread
    ON notifications(user_id, is_read) WHERE is_read = FALSE;

-- ============================================================
-- SEED-DATEN: Kategorien + Beispiel-Gegenstaende
-- ============================================================
INSERT INTO object_categories (name) VALUES
    ('Taschenrechner'),
    ('Buecher'),
    ('Sportgeraete'),
    ('Laborbedarf'),
    ('Sonstiges')
ON CONFLICT (name) DO NOTHING;

INSERT INTO objects (name, category_id) VALUES
    ('TI-30 Taschenrechner', (SELECT id FROM object_categories WHERE name = 'Taschenrechner')),
    ('Grafikrechner TI-84',  (SELECT id FROM object_categories WHERE name = 'Taschenrechner')),
    ('Mathematik Buch 5. Klasse', (SELECT id FROM object_categories WHERE name = 'Buecher'))
ON CONFLICT DO NOTHING;

-- ============================================================
-- HILFSVIEW: Durchschnittspreis pro Gegenstand
-- ============================================================
CREATE OR REPLACE VIEW v_avg_credits_per_object AS
SELECT
    o.id   AS object_id,
    o.name AS object_name,
    AVG(br.credits_offered)::NUMERIC(10,2) AS avg_credits,
    COUNT(br.id) AS request_count
FROM objects o
LEFT JOIN borrow_requests br
       ON br.object_id = o.id AND br.status = 'returned'
GROUP BY o.id, o.name;
