from typing import Annotated, Literal

from pydantic import BaseModel, Field, StringConstraints

from app.schemas.ai_schemas import Language
from app.schemas.common import StrictInputModel
from app.schemas.user import NormalizedEmail, Password, UserCreate

Code = Annotated[str, StringConstraints(strip_whitespace=True, pattern=r"^\d{6}$")]


class LoginRequest(StrictInputModel):
    email: NormalizedEmail
    password: str = Field(min_length=1, max_length=128)
    language: Language = Field(
        default=Language.URDU_ENGLISH, description="Language of a verification email."
    )


class RefreshRequest(StrictInputModel):
    refresh_token: str = Field(min_length=1)


class TokenPair(BaseModel):
    access_token: str
    refresh_token: str
    token_type: Literal["bearer"] = "bearer"  # noqa: S105 (OAuth2 token type)
    expires_in: int = Field(description="Access-token lifetime in seconds")


class RegisterRequest(UserCreate):
    language: Language = Field(
        default=Language.URDU_ENGLISH, description="Language of the verification email."
    )


class RegisterResponse(BaseModel):
    email: str
    verification_required: Literal[True] = True
    resend_after_seconds: int = Field(description="When the app may ask for a new code.")


class VerifyEmailRequest(StrictInputModel):
    email: NormalizedEmail
    code: Code


class EmailRequest(StrictInputModel):
    """Resend a verification code / forgot password."""

    email: NormalizedEmail
    language: Language = Language.URDU_ENGLISH


class CodeSentResponse(BaseModel):
    """Always the same answer, whether or not the email has an account."""

    message: str = "If this email has an account, a code has been sent to it."
    resend_after_seconds: int


class ResetPasswordRequest(StrictInputModel):
    email: NormalizedEmail
    code: Code
    new_password: Password
