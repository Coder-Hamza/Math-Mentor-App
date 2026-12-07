"""Login rate limiting: too many wrong passwords for one email -> blocked for a while.

Failures live in the ``login_failures`` table so every server instance (serverless hosting
runs many) sees the same count. Emails are stored only as SHA-256 hashes.
"""

import hashlib
import math
from collections.abc import Callable
from datetime import UTC, datetime, timedelta

from sqlalchemy import delete, func, select
from sqlalchemy.orm import Session

from app.models.login_failure import LoginFailure


def email_key(email: str) -> str:
    """Case-insensitive, non-reversible key for an email address."""
    return hashlib.sha256(email.strip().lower().encode()).hexdigest()


def _utcnow() -> datetime:
    return datetime.now(UTC)


class LoginThrottle:
    def __init__(
        self,
        session: Session,
        *,
        max_failures: int,
        window: timedelta,
        clock: Callable[[], datetime] = _utcnow,
    ) -> None:
        self._session = session
        self._max_failures = max_failures
        self._window = window
        self._clock = clock

    def retry_after_seconds(self, email: str) -> int:
        """0 if this email may try to log in now, else seconds until it may."""
        since = self._clock() - self._window
        count, oldest = self._session.execute(
            select(func.count(LoginFailure.id), func.min(LoginFailure.created_at)).where(
                LoginFailure.email_key == email_key(email), LoginFailure.created_at > since
            )
        ).one()
        if count < self._max_failures or oldest is None:
            return 0
        remaining = (oldest + self._window - self._clock()).total_seconds()
        return max(1, math.ceil(remaining))

    def record_failure(self, email: str) -> None:
        self._session.add(LoginFailure(email_key=email_key(email), created_at=self._clock()))
        # Old rows are useless: drop everything outside the window while we are here.
        self._session.execute(
            delete(LoginFailure).where(LoginFailure.created_at <= self._clock() - self._window)
        )

    def clear(self, email: str) -> None:
        """A successful login forgets earlier failures for this email."""
        self._session.execute(
            delete(LoginFailure).where(LoginFailure.email_key == email_key(email))
        )
