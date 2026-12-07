"""Email transports: SMTP (faked smtplib), dev log sender and the dependency's choice."""

import logging
import smtplib
from email.message import EmailMessage
from typing import Any, ClassVar, Self

import pytest

from app.core.config import Settings
from app.core.errors import EmailUnavailableError
from app.services.email import sender as sender_module
from app.services.email.codes import generate_code
from app.services.email.sender import LogEmailSender, SmtpEmailSender, get_email_sender

DB = "postgresql+psycopg://u:p@h/db"


def _settings(**overrides: Any) -> Settings:
    values: dict[str, Any] = {
        "database_url": DB,
        "smtp_user": "mentor.app@gmail.com",
        "smtp_password": "abcd efgh ijkl mnop",
    } | overrides
    return Settings(**values)


class FakeSmtp:
    instances: ClassVar[list[FakeSmtp]] = []

    def __init__(self, host: str, port: int, *, timeout: float, context: object) -> None:
        self.host, self.port, self.timeout, self.context = host, port, timeout, context
        self.logins: list[tuple[str, str]] = []
        self.messages: list[EmailMessage] = []
        FakeSmtp.instances.append(self)

    def __enter__(self) -> Self:
        return self

    def __exit__(self, *_: object) -> None:
        return None

    def login(self, user: str, password: str) -> None:
        self.logins.append((user, password))

    def send_message(self, message: EmailMessage) -> None:
        self.messages.append(message)


class BrokenSmtp(FakeSmtp):
    def login(self, user: str, password: str) -> None:
        raise smtplib.SMTPAuthenticationError(535, b"bad credentials")


@pytest.fixture(autouse=True)
def _reset() -> None:
    FakeSmtp.instances.clear()


def test_smtp_sender_logs_in_and_sends(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(sender_module.smtplib, "SMTP_SSL", FakeSmtp)
    SmtpEmailSender(_settings()).send("sana@example.com", "Your code 123456", "Code: 123456")

    smtp = FakeSmtp.instances[0]
    assert (smtp.host, smtp.port, smtp.timeout) == ("smtp.gmail.com", 465, 15)
    assert smtp.logins == [("mentor.app@gmail.com", "abcd efgh ijkl mnop")]
    message = smtp.messages[0]
    assert message["To"] == "sana@example.com"
    assert message["From"] == "MathMentor AI <mentor.app@gmail.com>"
    assert message["Subject"] == "Your code 123456"
    assert "Code: 123456" in message.get_content()


def test_smtp_failure_is_503_and_logs_no_address_or_code(
    monkeypatch: pytest.MonkeyPatch, caplog: pytest.LogCaptureFixture
) -> None:
    monkeypatch.setattr(sender_module.smtplib, "SMTP_SSL", BrokenSmtp)
    with caplog.at_level(logging.ERROR), pytest.raises(EmailUnavailableError):
        SmtpEmailSender(_settings()).send("sana@example.com", "Code 123456", "123456")
    assert "SMTPAuthenticationError" in caplog.text
    assert "sana@example.com" not in caplog.text
    assert "123456" not in caplog.text


def test_network_error_is_503(monkeypatch: pytest.MonkeyPatch) -> None:
    def refuse(*_: object, **__: object) -> None:
        raise ConnectionRefusedError

    monkeypatch.setattr(sender_module.smtplib, "SMTP_SSL", refuse)
    with pytest.raises(EmailUnavailableError):
        SmtpEmailSender(_settings()).send("a@b.co", "s", "b")


def test_log_sender_writes_the_email(caplog: pytest.LogCaptureFixture) -> None:
    with caplog.at_level(logging.WARNING):
        LogEmailSender().send("a@b.co", "Subject", "Code 654321")
    assert "654321" in caplog.text


@pytest.mark.parametrize(
    ("overrides", "expected"),
    [
        ({}, SmtpEmailSender),
        ({"smtp_user": None, "smtp_password": None, "app_env": "development"}, LogEmailSender),
        ({"smtp_password": None, "app_env": "development"}, LogEmailSender),
    ],
)
def test_dependency_picks_the_transport(
    monkeypatch: pytest.MonkeyPatch, overrides: dict[str, Any], expected: type
) -> None:
    monkeypatch.setattr(sender_module, "get_settings", lambda: _settings(**overrides))
    assert isinstance(get_email_sender(), expected)


def test_production_without_smtp_refuses(monkeypatch: pytest.MonkeyPatch) -> None:
    settings = _settings(smtp_user=None, smtp_password=None, app_env="production")
    monkeypatch.setattr(sender_module, "get_settings", lambda: settings)
    with pytest.raises(EmailUnavailableError):
        get_email_sender()


def test_smtp_configured_needs_both_values() -> None:
    assert _settings().smtp_configured
    assert not _settings(smtp_password=None).smtp_configured
    assert not _settings(smtp_user=None).smtp_configured


def test_codes_are_six_random_digits() -> None:
    codes = {generate_code() for _ in range(200)}
    assert all(len(c) == 6 and c.isdigit() for c in codes)
    assert len(codes) > 150
