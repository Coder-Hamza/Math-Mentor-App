import pytest
from sqlalchemy.orm import Session

from app.core.config import SYLLABUS_DIR, Settings, get_settings
from app.database.session import get_db, get_engine


def test_settings_loaded_and_cached() -> None:
    settings = get_settings()
    assert settings is get_settings()
    assert settings.database_url.startswith("postgresql+psycopg://")


def test_secrets_are_masked_in_repr() -> None:
    settings = Settings(database_url="postgresql+psycopg://u:p@h/db", gemini_api_key="real-key")
    assert "real-key" not in repr(settings)
    assert settings.gemini_api_key is not None
    assert settings.gemini_api_key.get_secret_value() == "real-key"


@pytest.mark.parametrize(
    "url",
    [
        "postgres://u:p@ep-x.neon.tech/db?sslmode=require",
        "postgresql://u:p@ep-x.neon.tech/db?sslmode=require",
        "postgresql+psycopg://u:p@ep-x.neon.tech/db?sslmode=require",
    ],
)
def test_hosted_database_urls_use_psycopg(url: str) -> None:
    settings = Settings(database_url=url, test_database_url=url)
    expected = "postgresql+psycopg://u:p@ep-x.neon.tech/db?sslmode=require"
    assert settings.database_url == expected
    assert settings.test_database_url == expected


def test_other_database_urls_are_left_alone() -> None:
    settings = Settings(database_url="sqlite://", test_database_url=None)
    assert settings.database_url == "sqlite://"
    assert settings.test_database_url is None


def test_login_rate_limit_defaults() -> None:
    settings = Settings(database_url="postgresql+psycopg://u:p@h/db")
    assert (settings.login_max_failures, settings.login_failure_window_minutes) == (5, 15)


def test_syllabus_dir_points_at_repo_folder() -> None:
    assert (SYLLABUS_DIR / "chapters" / "units.json").is_file()


def test_engine_is_lazy_singleton() -> None:
    assert get_engine() is get_engine()


def test_get_db_yields_session_and_closes() -> None:
    gen = get_db()
    session = next(gen)
    assert isinstance(session, Session)
    gen.close()
