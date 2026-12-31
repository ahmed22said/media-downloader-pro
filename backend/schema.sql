-- Media Downloader Pro — PostgreSQL schema
-- The app creates these tables automatically via SQLAlchemy for local dev
-- (SQLite by default). For production Postgres, either let SQLAlchemy
-- create_all run once, or apply this file / migrations/001_init.py.
-- UUIDs are stored as VARCHAR(36) to match the SQLAlchemy models exactly.

CREATE TABLE IF NOT EXISTS users (
    id VARCHAR(36) PRIMARY KEY,
    email VARCHAR(320) NOT NULL UNIQUE,
    password_hash VARCHAR(512) NOT NULL,  -- pbkdf2_sha256$iter$salt$hash, never plaintext
    display_name VARCHAR(120),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ix_users_email ON users (email);

CREATE TABLE IF NOT EXISTS subscriptions (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    product_id VARCHAR(200) NOT NULL,
    purchase_token TEXT NOT NULL,
    status VARCHAR(50) NOT NULL DEFAULT 'unknown',
    expiry_time TIMESTAMPTZ,
    auto_renewing BOOLEAN,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ix_subscriptions_user_id ON subscriptions (user_id);

CREATE TABLE IF NOT EXISTS subscription_transactions (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    subscription_id VARCHAR(36) REFERENCES subscriptions(id) ON DELETE SET NULL,
    product_id VARCHAR(200) NOT NULL,
    order_id VARCHAR(200),
    raw_response TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ix_subscription_transactions_user_id ON subscription_transactions (user_id);

CREATE TABLE IF NOT EXISTS download_tasks (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    source_url TEXT NOT NULL,
    platform VARCHAR(50) NOT NULL DEFAULT 'direct',
    status VARCHAR(30) NOT NULL DEFAULT 'queued',
    title VARCHAR(500),
    content_type VARCHAR(200),
    content_length INTEGER,
    error_message TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ix_download_tasks_user_id ON download_tasks (user_id);

CREATE TABLE IF NOT EXISTS download_history (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    task_id VARCHAR(36) REFERENCES download_tasks(id) ON DELETE SET NULL,
    source_url TEXT NOT NULL,
    platform VARCHAR(50) NOT NULL DEFAULT 'direct',
    title VARCHAR(500),
    file_size_bytes INTEGER,
    status VARCHAR(30) NOT NULL DEFAULT 'completed',
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ix_download_history_user_id ON download_history (user_id);

CREATE TABLE IF NOT EXISTS media_metadata (
    id VARCHAR(36) PRIMARY KEY,
    task_id VARCHAR(36) REFERENCES download_tasks(id) ON DELETE CASCADE,
    source_url TEXT NOT NULL,
    platform VARCHAR(50) NOT NULL DEFAULT 'direct',
    content_type VARCHAR(200),
    content_length INTEGER,
    extra_json TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ix_media_metadata_task_id ON media_metadata (task_id);

CREATE TABLE IF NOT EXISTS platform_providers (
    id VARCHAR(36) PRIMARY KEY,
    key VARCHAR(50) NOT NULL UNIQUE,
    name VARCHAR(100) NOT NULL,
    domains_json TEXT NOT NULL DEFAULT '[]',
    capability VARCHAR(80) NOT NULL,
    guidance TEXT NOT NULL,
    is_enabled BOOLEAN NOT NULL DEFAULT TRUE
);
CREATE INDEX IF NOT EXISTS ix_platform_providers_key ON platform_providers (key);

CREATE TABLE IF NOT EXISTS user_settings (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
    language VARCHAR(10) NOT NULL DEFAULT 'ar',
    theme VARCHAR(20) NOT NULL DEFAULT 'system',
    download_quality VARCHAR(20) NOT NULL DEFAULT 'best',
    wifi_only BOOLEAN NOT NULL DEFAULT FALSE,
    notifications_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS error_logs (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36),
    endpoint VARCHAR(300),
    method VARCHAR(10),
    status_code INTEGER,
    message TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ix_error_logs_user_id ON error_logs (user_id);
