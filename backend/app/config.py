import os
from dataclasses import dataclass, field


def _int_env(name: str, default: int) -> int:
    try:
        return int(os.getenv(name, str(default)))
    except ValueError:
        return default


@dataclass
class Settings:
    database_url: str = field(default_factory=lambda: os.getenv("DATABASE_URL", "sqlite:///./media_downloader.db"))
    jwt_secret: str = field(default_factory=lambda: os.getenv("JWT_SECRET", "dev-only-change-me"))
    jwt_algorithm: str = field(default_factory=lambda: os.getenv("JWT_ALGORITHM", "HS256"))
    access_token_expire_minutes: int = field(default_factory=lambda: _int_env("ACCESS_TOKEN_EXPIRE_MINUTES", 1440))
    cors_origins: list = field(default_factory=lambda: [o.strip() for o in os.getenv("CORS_ORIGINS", "http://localhost:3000").split(",") if o.strip()])
    rate_limit_requests: int = field(default_factory=lambda: _int_env("RATE_LIMIT_REQUESTS", 120))
    rate_limit_window_seconds: int = field(default_factory=lambda: _int_env("RATE_LIMIT_WINDOW_SECONDS", 60))
    analysis_timeout_seconds: float = field(default_factory=lambda: float(os.getenv("ANALYSIS_TIMEOUT_SECONDS", "5")))
    analysis_max_content_length_bytes: int = field(default_factory=lambda: _int_env("ANALYSIS_MAX_CONTENT_LENGTH_BYTES", 2 * 1024**3))
    redis_url: str | None = field(default_factory=lambda: os.getenv("REDIS_URL") or None)
    google_play_service_account_json: str | None = field(default_factory=lambda: os.getenv("GOOGLE_PLAY_SERVICE_ACCOUNT_JSON") or None)
    google_play_package_name: str | None = field(default_factory=lambda: os.getenv("GOOGLE_PLAY_PACKAGE_NAME") or None)


def get_settings() -> Settings:
    return Settings()
