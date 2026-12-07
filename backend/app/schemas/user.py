import re
from datetime import datetime
from typing import Annotated

from pydantic import AfterValidator, EmailStr, Field, StringConstraints

from app.schemas.common import ORMReadModel, StrictInputModel

MAX_EMAIL_LENGTH = 254
MIN_PASSWORD_LENGTH = 8
MAX_PASSWORD_LENGTH = 128

# Letters of any script (so Urdu names work), single spaces, and . ' - between them.
_NAME = re.compile(r"^[^\W\d_]+(?:[ .'\-]{1,2}[^\W\d_]+)*\.?$")
_LETTER = re.compile(r"[^\W\d_]")
_DIGIT = re.compile(r"\d")


def _normalize_email(value: str) -> str:
    return value.strip().lower()


def _check_name(value: str) -> str:
    value = " ".join(value.split())
    if len(value) < 2 or not _NAME.match(value):
        raise ValueError("name may contain only letters, spaces, dots, apostrophes and hyphens")
    return value


def _check_new_password(value: str) -> str:
    if value != value.strip():
        raise ValueError("password must not start or end with a space")
    if not _LETTER.search(value) or not _DIGIT.search(value):
        raise ValueError("password must contain at least one letter and one number")
    return value


NormalizedEmail = Annotated[
    EmailStr, Field(max_length=MAX_EMAIL_LENGTH), AfterValidator(_normalize_email)
]
Name = Annotated[
    str,
    StringConstraints(strip_whitespace=True, min_length=2, max_length=100),
    AfterValidator(_check_name),
]
# A password chosen now (register, reset). Login accepts any stored password.
Password = Annotated[
    str,
    Field(min_length=MIN_PASSWORD_LENGTH, max_length=MAX_PASSWORD_LENGTH),
    AfterValidator(_check_new_password),
]


class UserCreate(StrictInputModel):
    email: NormalizedEmail
    name: Name
    password: Password


class UserUpdate(StrictInputModel):
    email: NormalizedEmail | None = None
    name: Name | None = None
    password: Password | None = None
    is_active: bool | None = None


class UserRead(ORMReadModel):
    """Public view of a user — never exposes the password hash."""

    id: int
    email: str
    name: str
    created_at: datetime
    is_active: bool
    email_verified: bool
