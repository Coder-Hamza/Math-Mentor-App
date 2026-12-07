"""Accounts: register -> email code -> verified; login; refresh; forgot/reset password.

A student can only use an email address they can read: registration emails a 6-digit
code and login is refused (403 email_not_verified) until that code has been typed.
"Forgot password" emails another code that lets the student choose a new password.
"""

from contextlib import suppress
from datetime import timedelta
from typing import Annotated, Any

from fastapi import APIRouter, Depends, status
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.api.deps import CurrentUser, SessionDep
from app.core.config import Settings, get_settings
from app.core.errors import (
    AppError,
    AuthenticationError,
    ConflictError,
    EmailNotVerifiedError,
    TooManyCodeRequestsError,
    TooManyLoginAttemptsError,
)
from app.core.security import hash_password
from app.core.tokens import InvalidTokenError, TokenType, create_token, decode_token
from app.models import CodePurpose, User
from app.repositories import UserRepository
from app.repositories.login_throttle import LoginThrottle
from app.schemas.ai_schemas import Language
from app.schemas.auth import (
    CodeSentResponse,
    EmailRequest,
    LoginRequest,
    RefreshRequest,
    RegisterRequest,
    RegisterResponse,
    ResetPasswordRequest,
    TokenPair,
    VerifyEmailRequest,
)
from app.schemas.error import ErrorResponse
from app.schemas.user import UserRead
from app.services import messages
from app.services.email.codes import EmailCodeService
from app.services.email.sender import EmailSender, get_email_sender
from app.services.messages import LocalizedText, localize

router = APIRouter(prefix="/auth", tags=["auth"])

EmailSenderDep = Annotated[EmailSender, Depends(get_email_sender)]

_UNAUTHORIZED: dict[int | str, dict[str, Any]] = {401: {"model": ErrorResponse}}
_CODE_ERRORS: dict[int | str, dict[str, Any]] = {
    429: {"model": ErrorResponse},
    503: {"model": ErrorResponse},
}
_EMAIL_TAKEN = "An account with this email already exists"


def _issue_tokens(user_id: int) -> TokenPair:
    return TokenPair(
        access_token=create_token(user_id, TokenType.ACCESS),
        refresh_token=create_token(user_id, TokenType.REFRESH),
        expires_in=get_settings().access_token_expire_minutes * 60,
    )


def _codes(session: Session) -> EmailCodeService:
    return EmailCodeService(session, get_settings())


def _send_code(
    session: Session,
    sender: EmailSender,
    user: User,
    purpose: CodePurpose,
    language: Language,
) -> None:
    """Create a code and email it. Commits only after the email has gone out; on any
    failure (too soon, mail server down) nothing from this request is kept."""
    try:
        _issue_and_email(session, sender, user, purpose, language)
    except AppError:
        session.rollback()
        raise
    session.commit()


def _issue_and_email(
    session: Session,
    sender: EmailSender,
    user: User,
    purpose: CodePurpose,
    language: Language,
) -> None:
    settings: Settings = get_settings()
    code = _codes(session).issue(user, purpose)
    subject: LocalizedText
    body: LocalizedText
    if purpose is CodePurpose.VERIFY_EMAIL:
        subject, body = messages.EMAIL_VERIFY_SUBJECT, messages.EMAIL_VERIFY_BODY
    else:
        subject, body = messages.EMAIL_RESET_SUBJECT, messages.EMAIL_RESET_BODY
    values = {"name": user.name, "code": code, "minutes": settings.email_code_ttl_minutes}
    sender.send(
        user.email,
        localize(subject, language).format(**values),
        localize(body, language).format(**values),
    )


def _resend_after() -> int:
    return get_settings().email_code_resend_seconds


@router.post(
    "/register",
    status_code=status.HTTP_201_CREATED,
    responses={409: {"model": ErrorResponse}, **_CODE_ERRORS},
    summary="Create a student account and email a verification code",
)
def register(
    data: RegisterRequest, session: SessionDep, sender: EmailSenderDep
) -> RegisterResponse:
    repo = UserRepository(session)
    user = repo.get_by_email(data.email)
    if user is not None and user.email_verified:
        raise ConflictError(_EMAIL_TAKEN)
    try:
        if user is None:
            user = repo.create(data)
        else:
            # Never confirmed, so nobody owns it yet: the new sign-up takes it over.
            user.name = data.name
            user.password_hash = hash_password(data.password)
        session.flush()
    except IntegrityError:  # concurrent registration with the same email
        session.rollback()
        raise ConflictError(_EMAIL_TAKEN) from None
    _send_code(session, sender, user, CodePurpose.VERIFY_EMAIL, data.language)
    return RegisterResponse(email=user.email, resend_after_seconds=_resend_after())


@router.post(
    "/verify-email",
    responses={400: {"model": ErrorResponse}},
    summary="Confirm the email with its 6-digit code; returns tokens",
)
def verify_email(data: VerifyEmailRequest, session: SessionDep) -> TokenPair:
    user = UserRepository(session).get_by_email(data.email)
    _codes(session).consume(user, CodePurpose.VERIFY_EMAIL, data.code)
    assert user is not None  # noqa: S101 (consume raised otherwise)
    user.email_verified = True
    session.commit()
    return _issue_tokens(user.id)


@router.post(
    "/resend-verification",
    status_code=status.HTTP_202_ACCEPTED,
    responses=_CODE_ERRORS,
    summary="Email a new verification code",
)
def resend_verification(
    data: EmailRequest, session: SessionDep, sender: EmailSenderDep
) -> CodeSentResponse:
    user = UserRepository(session).get_by_email(data.email)
    if user is not None and user.is_active and not user.email_verified:
        _send_code(session, sender, user, CodePurpose.VERIFY_EMAIL, data.language)
    return CodeSentResponse(resend_after_seconds=_resend_after())


@router.post(
    "/forgot-password",
    status_code=status.HTTP_202_ACCEPTED,
    responses=_CODE_ERRORS,
    summary="Email a password-reset code",
)
def forgot_password(
    data: EmailRequest, session: SessionDep, sender: EmailSenderDep
) -> CodeSentResponse:
    user = UserRepository(session).get_by_email(data.email)
    if user is not None and user.is_active:
        _send_code(session, sender, user, CodePurpose.RESET_PASSWORD, data.language)
    return CodeSentResponse(resend_after_seconds=_resend_after())


@router.post(
    "/reset-password",
    responses={400: {"model": ErrorResponse}},
    summary="Set a new password with the emailed code; returns tokens",
)
def reset_password(data: ResetPasswordRequest, session: SessionDep) -> TokenPair:
    user = UserRepository(session).get_by_email(data.email)
    _codes(session).consume(user, CodePurpose.RESET_PASSWORD, data.code)
    assert user is not None  # noqa: S101 (consume raised otherwise)
    user.password_hash = hash_password(data.new_password)
    user.email_verified = True  # reading the code proves the address is theirs
    _throttle(session).clear(user.email)
    session.commit()
    return _issue_tokens(user.id)


def _throttle(session: Session) -> LoginThrottle:
    settings = get_settings()
    return LoginThrottle(
        session,
        max_failures=settings.login_max_failures,
        window=timedelta(minutes=settings.login_failure_window_minutes),
    )


@router.post(
    "/login",
    responses=_UNAUTHORIZED | {403: {"model": ErrorResponse}} | _CODE_ERRORS,
    summary="Log in and get tokens",
)
def login(data: LoginRequest, session: SessionDep, sender: EmailSenderDep) -> TokenPair:
    throttle = _throttle(session)
    wait = throttle.retry_after_seconds(data.email)
    if wait:
        raise TooManyLoginAttemptsError(wait)
    user = UserRepository(session).authenticate(data.email, data.password)
    if user is None:
        throttle.record_failure(data.email)
        session.commit()
        raise AuthenticationError("Incorrect email or password")
    throttle.clear(data.email)
    session.commit()
    if not user.email_verified:
        # Send a fresh code unless one was sent moments ago; the app opens the code screen.
        with suppress(TooManyCodeRequestsError):  # a code sent moments ago still works
            _send_code(session, sender, user, CodePurpose.VERIFY_EMAIL, data.language)
        raise EmailNotVerifiedError("Please confirm your email with the code we sent you.")
    return _issue_tokens(user.id)


@router.post("/refresh", responses=_UNAUTHORIZED, summary="Exchange a refresh token")
def refresh(data: RefreshRequest, session: SessionDep) -> TokenPair:
    try:
        user_id = decode_token(data.refresh_token, TokenType.REFRESH)
    except InvalidTokenError:
        raise AuthenticationError("Invalid or expired refresh token") from None
    user = UserRepository(session).get(user_id)
    if user is None or not user.is_active:
        raise AuthenticationError("Invalid or expired refresh token")
    return _issue_tokens(user.id)


@router.get("/me", responses=_UNAUTHORIZED, summary="Current user")
def me(user: CurrentUser) -> UserRead:
    return UserRead.model_validate(user)
