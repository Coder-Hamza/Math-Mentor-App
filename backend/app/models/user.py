from datetime import datetime
from typing import TYPE_CHECKING

from sqlalchemy import DateTime, String, false, func, true
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database.base import Base

if TYPE_CHECKING:
    from app.models.practice_attempt import PracticeAttempt
    from app.models.student_progress import StudentProgress


class User(Base):
    __tablename__ = "users"

    email: Mapped[str] = mapped_column(String(255), unique=True, index=True)
    password_hash: Mapped[str] = mapped_column(String(255))
    name: Mapped[str] = mapped_column(String(100))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    is_active: Mapped[bool] = mapped_column(default=True, server_default=true())
    # Set once the student types the 6-digit code we emailed (or resets the password by
    # email). Login is refused until then, so nobody can use an address they don't own.
    email_verified: Mapped[bool] = mapped_column(default=False, server_default=false())

    progress: Mapped[list[StudentProgress]] = relationship(
        back_populates="user", cascade="all, delete-orphan", passive_deletes=True
    )
    attempts: Mapped[list[PracticeAttempt]] = relationship(
        back_populates="user", cascade="all, delete-orphan", passive_deletes=True
    )

    def __repr__(self) -> str:  # never include password_hash
        return f"User(id={self.id!r}, email={self.email!r})"
