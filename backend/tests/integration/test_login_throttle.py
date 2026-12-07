"""LoginThrottle against the real test database (with a controllable clock)."""

from datetime import UTC, datetime, timedelta

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models import LoginFailure
from app.repositories.login_throttle import LoginThrottle, email_key

WINDOW = timedelta(minutes=15)
START = datetime(2026, 11, 13, 10, 0, tzinfo=UTC)


class Clock:
    def __init__(self) -> None:
        self.now = START

    def __call__(self) -> datetime:
        return self.now


def _throttle(session: Session, clock: Clock, max_failures: int = 3) -> LoginThrottle:
    return LoginThrottle(session, max_failures=max_failures, window=WINDOW, clock=clock)


def _rows(session: Session) -> int:
    return session.execute(select(func.count(LoginFailure.id))).scalar_one()


def test_email_key_is_case_insensitive_hash() -> None:
    assert email_key(" Sana@Example.com ") == email_key("sana@example.com")
    assert len(email_key("a@b.c")) == 64
    assert "sana" not in email_key("sana@example.com")


def test_blocks_after_max_failures_until_oldest_leaves_window(db_session: Session) -> None:
    clock = Clock()
    throttle = _throttle(db_session, clock)
    for minute in range(3):
        assert throttle.retry_after_seconds("a@example.com") == 0
        clock.now = START + timedelta(minutes=minute)
        throttle.record_failure("a@example.com")
    clock.now = START + timedelta(minutes=2)
    # Oldest failure (10:00) leaves the 15-minute window at 10:15 -> 13 minutes to wait.
    assert throttle.retry_after_seconds("A@Example.com") == 13 * 60
    clock.now = START + timedelta(minutes=15, seconds=1)
    assert throttle.retry_after_seconds("a@example.com") == 0


def test_other_emails_are_not_affected(db_session: Session) -> None:
    clock = Clock()
    throttle = _throttle(db_session, clock, max_failures=1)
    throttle.record_failure("a@example.com")
    assert throttle.retry_after_seconds("a@example.com") > 0
    assert throttle.retry_after_seconds("b@example.com") == 0


def test_wait_is_at_least_one_second(db_session: Session) -> None:
    clock = Clock()
    throttle = _throttle(db_session, clock, max_failures=1)
    throttle.record_failure("a@example.com")
    clock.now = START + WINDOW - timedelta(milliseconds=1)
    assert throttle.retry_after_seconds("a@example.com") == 1


def test_clear_forgets_failures(db_session: Session) -> None:
    clock = Clock()
    throttle = _throttle(db_session, clock, max_failures=1)
    throttle.record_failure("a@example.com")
    throttle.record_failure("b@example.com")
    throttle.clear("A@example.com")
    assert throttle.retry_after_seconds("a@example.com") == 0
    assert throttle.retry_after_seconds("b@example.com") > 0


def test_old_failures_are_deleted(db_session: Session) -> None:
    clock = Clock()
    throttle = _throttle(db_session, clock)
    throttle.record_failure("a@example.com")
    throttle.record_failure("b@example.com")
    assert _rows(db_session) == 2
    clock.now = START + WINDOW + timedelta(minutes=1)
    throttle.record_failure("c@example.com")
    assert _rows(db_session) == 1  # only the new one is left
    assert "LoginFailure(email_key=" in repr(db_session.scalars(select(LoginFailure)).one())
