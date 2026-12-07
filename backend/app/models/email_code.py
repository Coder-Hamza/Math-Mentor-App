from datetime import datetime
from enum import StrEnum

from sqlalchemy import DateTime, ForeignKey, String, false, func
from sqlalchemy.orm import Mapped, mapped_column

from app.database.base import Base


class CodePurpose(StrEnum):
    VERIFY_EMAIL = "verify_email"
    RESET_PASSWORD = "reset_password"  # noqa: S105 (a purpose, not a password)


class EmailCode(Base):
    """A 6-digit code emailed to a student (see ``EmailCodeService``).

    Only an HMAC of the code is stored. A code expires after a few minutes, allows a few
    wrong tries, and is deleted once used. Old rows are kept until they expire because
    they count towards the per-hour sending limit.
    """

    __tablename__ = "email_codes"

    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    purpose: Mapped[str] = mapped_column(String(20))
    code_hash: Mapped[str] = mapped_column(String(64))
    attempts: Mapped[int] = mapped_column(default=0, server_default="0")
    used: Mapped[bool] = mapped_column(default=False, server_default=false())
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), index=True
    )

    def __repr__(self) -> str:  # never include code_hash
        return f"EmailCode(user_id={self.user_id!r}, purpose={self.purpose!r})"
