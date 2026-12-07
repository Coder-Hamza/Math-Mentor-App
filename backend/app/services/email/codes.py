"""Issuing and checking the 6-digit email codes.

* Codes come from ``secrets`` and only an HMAC (keyed with SECRET_KEY) is stored.
* A new code replaces the previous one for the same purpose.
* Limits: one code per ``email_code_resend_seconds``, ``email_codes_per_hour`` per hour,
  ``email_code_max_attempts`` wrong tries, valid ``email_code_ttl_minutes`` minutes.
* Every failure is the same ``InvalidCodeError``, so a guesser learns nothing.
"""

import hashlib
import hmac
import math
import secrets
from collections.abc import Callable
from datetime import UTC, datetime, timedelta

from sqlalchemy import delete, func, select, update
from sqlalchemy.orm import Session

from app.core.config import Settings
from app.core.errors import InvalidCodeError, TooManyCodeRequestsError
from app.models.email_code import CodePurpose, EmailCode
from app.models.user import User

CODE_DIGITS = 6
_HOUR = timedelta(hours=1)


def _utcnow() -> datetime:
    return datetime.now(UTC)


def generate_code() -> str:
    return f"{secrets.randbelow(10**CODE_DIGITS):0{CODE_DIGITS}d}"


class EmailCodeService:
    def __init__(
        self, session: Session, settings: Settings, clock: Callable[[], datetime] = _utcnow
    ) -> None:
        self._session = session
        self._settings = settings
        self._clock = clock

    def _hash(self, user_id: int, purpose: CodePurpose, code: str) -> str:
        key = self._settings.secret_key.get_secret_value().encode()
        message = f"{user_id}:{purpose.value}:{code}".encode()
        return hmac.new(key, message, hashlib.sha256).hexdigest()

    def retry_after_seconds(self, user: User, purpose: CodePurpose) -> int:
        """0 if a new code may be sent now, else how long to wait."""
        now = self._clock()
        count, newest, oldest = self._session.execute(
            select(
                func.count(EmailCode.id),
                func.max(EmailCode.created_at),
                func.min(EmailCode.created_at),
            ).where(
                EmailCode.user_id == user.id,
                EmailCode.purpose == purpose.value,
                EmailCode.created_at > now - _HOUR,
            )
        ).one()
        waits = [0.0]
        if newest is not None:
            cooldown = timedelta(seconds=self._settings.email_code_resend_seconds)
            waits.append((newest + cooldown - now).total_seconds())
        if count >= self._settings.email_codes_per_hour and oldest is not None:
            waits.append((oldest + _HOUR - now).total_seconds())
        wait = max(waits)
        return math.ceil(wait) if wait > 0 else 0

    def issue(self, user: User, purpose: CodePurpose) -> str:
        """Create a fresh code (the caller emails it). Raises if asked too often."""
        wait = self.retry_after_seconds(user, purpose)
        if wait:
            raise TooManyCodeRequestsError(wait)
        now = self._clock()
        # Earlier codes stop working; their rows stay for the hourly count until expired.
        self._session.execute(
            update(EmailCode)
            .where(EmailCode.user_id == user.id, EmailCode.purpose == purpose.value)
            .values(used=True)
        )
        self._session.execute(delete(EmailCode).where(EmailCode.created_at <= now - _HOUR))
        code = generate_code()
        self._session.add(
            EmailCode(
                user_id=user.id,
                purpose=purpose.value,
                code_hash=self._hash(user.id, purpose, code),
                expires_at=now + timedelta(minutes=self._settings.email_code_ttl_minutes),
                created_at=now,
            )
        )
        self._session.flush()
        return code

    def consume(self, user: User | None, purpose: CodePurpose, code: str) -> None:
        """Accept the code once, or raise ``InvalidCodeError``."""
        if user is None:
            raise InvalidCodeError("The code is wrong or has expired.")
        now = self._clock()
        row = self._session.scalars(
            select(EmailCode)
            .where(
                EmailCode.user_id == user.id,
                EmailCode.purpose == purpose.value,
                EmailCode.used.is_(False),
                EmailCode.expires_at > now,
            )
            .order_by(EmailCode.created_at.desc())
            .with_for_update()
        ).first()
        if row is None:
            raise InvalidCodeError("The code is wrong or has expired. Ask for a new code.")
        if not hmac.compare_digest(row.code_hash, self._hash(user.id, purpose, code)):
            row.attempts += 1
            if row.attempts >= self._settings.email_code_max_attempts:
                row.used = True
                self._session.commit()
                raise InvalidCodeError("Too many wrong tries. Ask for a new code.")
            self._session.commit()
            raise InvalidCodeError("The code is wrong. Please check the email and try again.")
        row.used = True
