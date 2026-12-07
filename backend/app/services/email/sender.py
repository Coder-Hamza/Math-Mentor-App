"""Email transports.

* ``SmtpEmailSender``: Gmail (or any SMTP server) over implicit TLS. Used whenever
  SMTP_USER and SMTP_PASSWORD are set.
* ``LogEmailSender``: development/test without SMTP. It writes the email to the log so a
  developer can read the code. It is never used in production.

``get_email_sender`` is a FastAPI dependency, so tests swap in a fake.
"""

import logging
import smtplib
import ssl
from email.message import EmailMessage
from email.utils import formataddr
from typing import Protocol

from app.core.config import Settings, get_settings
from app.core.errors import EmailUnavailableError

logger = logging.getLogger(__name__)


class EmailSender(Protocol):
    def send(self, to: str, subject: str, body: str) -> None:
        """Send a plain-text email; raise ``EmailUnavailableError`` on failure."""


class SmtpEmailSender:
    def __init__(self, settings: Settings) -> None:
        self._settings = settings

    def send(self, to: str, subject: str, body: str) -> None:
        s = self._settings
        assert s.smtp_user is not None and s.smtp_password is not None  # noqa: S101
        message = EmailMessage()
        message["From"] = formataddr((s.email_from_name, s.smtp_user))
        message["To"] = to
        message["Subject"] = subject
        message.set_content(body)
        try:
            with smtplib.SMTP_SSL(
                s.smtp_host,
                s.smtp_port,
                timeout=s.smtp_timeout_seconds,
                context=ssl.create_default_context(),
            ) as smtp:
                smtp.login(s.smtp_user, s.smtp_password.get_secret_value())
                smtp.send_message(message)
        except (smtplib.SMTPException, OSError) as exc:
            # Never log the address or the code; the exception type is enough.
            logger.error("Email could not be sent: %s", type(exc).__name__)
            raise EmailUnavailableError(
                "The email could not be sent. Please try again in a few minutes."
            ) from None


class LogEmailSender:
    """Development only: the email (with its code) goes to the log."""

    def send(self, to: str, subject: str, body: str) -> None:
        logger.warning("DEV EMAIL (SMTP not configured) to %s | %s\n%s", to, subject, body)


def get_email_sender() -> EmailSender:
    settings = get_settings()
    if settings.smtp_configured:
        return SmtpEmailSender(settings)
    if settings.app_env == "production":
        logger.error("SMTP_USER / SMTP_PASSWORD are not set; email codes are unavailable")
        raise EmailUnavailableError("Email is not configured on the server.")
    return LogEmailSender()
