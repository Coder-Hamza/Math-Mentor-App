"""Domain errors. API handlers translate these into the standard error envelope."""

from collections.abc import Mapping
from typing import Any


class AppError(Exception):
    status_code = 400
    code = "bad_request"

    def __init__(
        self,
        message: str,
        *,
        headers: Mapping[str, str] | None = None,
        details: list[dict[str, Any]] | None = None,
    ) -> None:
        super().__init__(message)
        self.message = message
        self.headers = dict(headers or {})
        self.details = details


class NotFoundError(AppError):
    status_code = 404
    code = "not_found"


class ConflictError(AppError):
    status_code = 409
    code = "conflict"


class TooManyLoginAttemptsError(AppError):
    status_code = 429
    code = "too_many_login_attempts"

    def __init__(self, retry_after_seconds: int) -> None:
        minutes = max(1, -(-retry_after_seconds // 60))  # round up
        super().__init__(
            f"Too many wrong passwords. Please try again in {minutes} minute(s).",
            headers={"Retry-After": str(retry_after_seconds)},
        )
        self.retry_after_seconds = retry_after_seconds


class EmailNotVerifiedError(AppError):
    """Right password, but the email address has not been confirmed yet."""

    status_code = 403
    code = "email_not_verified"


class InvalidCodeError(AppError):
    """Wrong, expired or used-up email code (one message, so nothing is revealed)."""

    status_code = 400
    code = "invalid_code"


class TooManyCodeRequestsError(AppError):
    status_code = 429
    code = "too_many_code_requests"

    def __init__(self, retry_after_seconds: int) -> None:
        super().__init__(
            "Too many codes requested. Please wait before asking for another one.",
            headers={"Retry-After": str(retry_after_seconds)},
        )
        self.retry_after_seconds = retry_after_seconds


class EmailUnavailableError(AppError):
    """The verification email could not be sent (mail server down or not configured)."""

    status_code = 503
    code = "email_unavailable"


class QuestionNotInChapterError(AppError):
    """The solver question is not maths, or clearly belongs to another chapter."""

    status_code = 422
    code = "question_not_in_chapter"

    def __init__(self, *, is_math: bool, suggested_unit: int | None) -> None:
        super().__init__(
            "This question does not belong to the chosen chapter."
            if is_math
            else "This is not an HSC-I mathematics question.",
            details=[{"is_math": is_math, "suggested_unit": suggested_unit}],
        )
        self.is_math = is_math
        self.suggested_unit = suggested_unit


class AuthenticationError(AppError):
    status_code = 401
    code = "not_authenticated"

    def __init__(self, message: str) -> None:
        super().__init__(message, headers={"WWW-Authenticate": "Bearer"})
