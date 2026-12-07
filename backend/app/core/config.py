"""Application settings loaded from environment variables / ``backend/.env``."""

from functools import lru_cache
from pathlib import Path
from typing import Literal

from pydantic import Field, SecretStr, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

BACKEND_DIR = Path(__file__).resolve().parents[2]
PROJECT_ROOT = BACKEND_DIR.parent
SYLLABUS_DIR = PROJECT_ROOT / "syllabus"


class Settings(BaseSettings):
    """Typed configuration. Secrets are ``SecretStr`` so they never appear in logs/reprs."""

    model_config = SettingsConfigDict(
        env_file=BACKEND_DIR / ".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    app_name: str = "MathMentor AI"
    app_env: Literal["development", "test", "production"] = "development"
    debug: bool = False
    api_v1_prefix: str = "/api/v1"
    log_level: Literal["DEBUG", "INFO", "WARNING", "ERROR", "CRITICAL"] = "INFO"
    # Comma-separated list. Browsers only — the native Android app does not send Origin.
    cors_origins: str = "http://localhost,http://10.0.2.2"

    # Hosted Postgres (Neon, Vercel) hands out "postgres://" / "postgresql://" URLs; they
    # are rewritten to the psycopg 3 driver SQLAlchemy uses here.
    database_url: str
    test_database_url: str | None = None

    # ---- Auth (JWT, HS256) ----
    secret_key: SecretStr = Field(min_length=32)
    jwt_algorithm: Literal["HS256"] = "HS256"
    access_token_expire_minutes: int = Field(default=60, gt=0)
    refresh_token_expire_days: int = Field(default=7, gt=0)
    # Login rate limiting: this many wrong passwords for one email within the window
    # blocks that email until the oldest failure leaves the window.
    login_max_failures: int = Field(default=5, gt=0)
    login_failure_window_minutes: int = Field(default=15, gt=0)

    # ---- Email codes (verification + password reset), sent with Gmail SMTP ----
    # SMTP_USER is the Gmail address, SMTP_PASSWORD a Google "App Password" (needs
    # 2-Step Verification). Without them, development/test log the email instead;
    # production refuses to start a code flow (503 email_unavailable).
    smtp_host: str = "smtp.gmail.com"
    smtp_port: int = Field(default=465, gt=0)  # implicit TLS
    smtp_user: str | None = None
    smtp_password: SecretStr | None = None
    smtp_timeout_seconds: float = Field(default=15, gt=0)
    email_from_name: str = "MathMentor AI"
    email_code_ttl_minutes: int = Field(default=10, gt=0)
    email_code_max_attempts: int = Field(default=5, gt=0)
    email_code_resend_seconds: int = Field(default=60, ge=0)
    email_codes_per_hour: int = Field(default=5, gt=0)

    @property
    def smtp_configured(self) -> bool:
        return bool(self.smtp_user and self.smtp_password)

    # ---- Gemini (free tier) ----
    gemini_api_key: SecretStr | None = None
    # gemini-2.5-flash returns 404 for new keys (Nov 2026). Fallback is tried only on 404.
    gemini_model: str = "gemini-3.5-flash"
    gemini_fallback_model: str | None = "gemini-3.1-flash-lite"
    gemini_timeout_seconds: float = Field(default=25, gt=0)  # per attempt
    gemini_max_retries: int = Field(default=2, ge=0, le=5)  # only for transient 5xx/network
    gemini_rate_limit_per_minute: int = Field(default=10, gt=0)
    gemini_rate_limit_per_day: int = Field(default=250, gt=0)

    # ---- Tutor pipeline ----
    # Hard cap for POST /tutor/ask: Gemini gets (tutor - sympy) seconds, SymPy gets the rest.
    tutor_timeout_seconds: float = Field(default=30, gt=0)
    sympy_timeout_seconds: float = Field(default=5, gt=0)

    # Hard cap for POST /solver/solve: full textbook solutions take Gemini longer.
    solver_timeout_seconds: float = Field(default=45, gt=0)
    # Before solving: does the question belong to the chosen chapter? (light model, fails open)
    solver_chapter_check: bool = True
    solver_chapter_check_seconds: float = Field(default=8, gt=0)

    @property
    def gemini_budget_seconds(self) -> float:
        return max(self.tutor_timeout_seconds - self.sympy_timeout_seconds, 1.0)

    @property
    def solver_gemini_budget_seconds(self) -> float:
        return max(self.solver_timeout_seconds - self.sympy_timeout_seconds, 1.0)

    @field_validator("database_url", "test_database_url")
    @classmethod
    def _use_psycopg_driver(cls, value: str | None) -> str | None:
        if value is None:
            return None
        for prefix in ("postgres://", "postgresql://"):
            if value.startswith(prefix):
                return "postgresql+psycopg://" + value.removeprefix(prefix)
        return value

    @field_validator("log_level", mode="before")
    @classmethod
    def _uppercase_log_level(cls, value: object) -> object:
        return value.strip().upper() if isinstance(value, str) else value

    @property
    def cors_origin_list(self) -> list[str]:
        return [origin.strip() for origin in self.cors_origins.split(",") if origin.strip()]


@lru_cache
def get_settings() -> Settings:
    """Return the cached settings instance (one parse per process)."""
    return Settings()
