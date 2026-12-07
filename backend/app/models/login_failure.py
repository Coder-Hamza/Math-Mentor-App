from datetime import datetime

from sqlalchemy import DateTime, String, func
from sqlalchemy.orm import Mapped, mapped_column

from app.database.base import Base


class LoginFailure(Base):
    """One failed login. Used to block password guessing (see ``LoginThrottle``).

    Stored in the database (not in memory) so the limit holds across every server
    instance, e.g. on serverless hosting. The email is kept only as a SHA-256 hash.
    """

    __tablename__ = "login_failures"

    email_key: Mapped[str] = mapped_column(String(64), index=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), index=True
    )

    def __repr__(self) -> str:
        return f"LoginFailure(email_key={self.email_key[:8]!r}..., created_at={self.created_at!r})"
