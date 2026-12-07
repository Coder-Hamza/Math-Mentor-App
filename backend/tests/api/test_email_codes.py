"""Email ownership: verification codes, resend limits, forgot/reset password, validation."""

from datetime import UTC, datetime, timedelta
from typing import Any

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import select, update
from sqlalchemy.orm import Session

from app.core.errors import EmailUnavailableError
from app.core.security import verify_password
from app.models import EmailCode, User
from app.repositories import UserRepository
from tests.api.conftest import EMAIL, PASSWORD, FakeEmailSender, assert_error

pytestmark = pytest.mark.integration

API = "/api/v1/auth"
NEW_EMAIL = "sana@example.com"
NEW_PASSWORD = "naya-password-9"


def _register(client: TestClient, **overrides: Any) -> Any:
    body = {"email": NEW_EMAIL, "name": "Sana Ahmed", "password": PASSWORD} | overrides
    return client.post(f"{API}/register", json=body)


def _age_codes(session: Session, seconds: int = 120) -> None:
    """Pretend every code was sent ``seconds`` ago (gets past the resend cooldown)."""
    rows = session.scalars(select(EmailCode)).all()
    for row in rows:
        row.created_at = row.created_at - timedelta(seconds=seconds)
    session.flush()


def _user(session: Session, email: str = NEW_EMAIL) -> User:
    user = UserRepository(session).get_by_email(email)
    assert user is not None
    return user


# ------------------------------------------------------------------ validation


class TestValidation:
    @pytest.mark.parametrize(
        "overrides",
        [
            {"name": "A"},  # too short
            {"name": "Sana123"},  # digits
            {"name": "Sana_Ahmed"},  # underscore
            {"name": "<script>"},
            {"name": "   "},
            {"password": "onlyletters"},  # needs a number
            {"password": "12345678"},  # needs a letter
            {"password": " leading-space-1"},
            {"password": "short-1"},  # 7 characters
            {"password": "x1" * 65},  # 130 characters
            {"email": "no-at-sign.com"},
            {"email": "sana@"},
            {"email": "sana@example"},
            {"email": "sana ahmed@example.com"},
            {"email": f"{'a' * 245}@example.com"},  # longer than 254
        ],
    )
    def test_bad_register_input_is_422(self, client: TestClient, overrides: dict[str, str]) -> None:
        response = _register(client, **overrides)
        assert response.status_code == 422
        assert_error(response.json(), "validation_error")

    @pytest.mark.parametrize(
        ("name", "stored"),
        [
            ("  Sana   Ahmed  ", "Sana Ahmed"),
            ("M. Hamza", "M. Hamza"),
            ("Muhammad Hamza Khan", "Muhammad Hamza Khan"),
            ("D'Souza-Ali", "D'Souza-Ali"),
            ("ثناء احمد", "ثناء احمد"),  # Urdu names are welcome
        ],
    )
    def test_good_names_are_accepted_and_tidied(
        self, client: TestClient, db_session: Session, name: str, stored: str
    ) -> None:
        assert _register(client, name=name).status_code == 201
        assert _user(db_session).name == stored

    def test_email_is_trimmed_and_lowercased(self, client: TestClient) -> None:
        response = _register(client, email="  Sana@Example.COM ")
        assert response.json()["email"] == NEW_EMAIL


# ------------------------------------------------------------------ verification


class TestVerification:
    def test_wrong_code_then_right_code(
        self, client: TestClient, db_session: Session, outbox: FakeEmailSender
    ) -> None:
        _register(client)
        code = outbox.last.code
        wrong = "000000" if code != "000000" else "111111"
        response = client.post(f"{API}/verify-email", json={"email": NEW_EMAIL, "code": wrong})
        assert response.status_code == 400
        assert_error(response.json(), "invalid_code")

        response = client.post(f"{API}/verify-email", json={"email": NEW_EMAIL, "code": code})
        assert response.status_code == 200
        assert set(response.json()) == {"access_token", "refresh_token", "token_type", "expires_in"}
        assert _user(db_session).email_verified is True

        # A code works only once.
        again = client.post(f"{API}/verify-email", json={"email": NEW_EMAIL, "code": code})
        assert again.status_code == 400

    def test_five_wrong_tries_kill_the_code(
        self, client: TestClient, outbox: FakeEmailSender
    ) -> None:
        _register(client)
        code = outbox.last.code
        wrong = "000000" if code != "000000" else "111111"
        for _ in range(5):
            client.post(f"{API}/verify-email", json={"email": NEW_EMAIL, "code": wrong})
        response = client.post(f"{API}/verify-email", json={"email": NEW_EMAIL, "code": code})
        assert response.status_code == 400
        assert "new code" in response.json()["error"]["message"]

    def test_expired_code_is_rejected(
        self, client: TestClient, db_session: Session, outbox: FakeEmailSender
    ) -> None:
        _register(client)
        db_session.execute(
            update(EmailCode).values(expires_at=datetime.now(UTC) - timedelta(seconds=1))
        )
        db_session.flush()
        response = client.post(
            f"{API}/verify-email", json={"email": NEW_EMAIL, "code": outbox.last.code}
        )
        assert response.status_code == 400
        assert_error(response.json(), "invalid_code")

    def test_unknown_email_gets_the_same_error(self, client: TestClient) -> None:
        response = client.post(
            f"{API}/verify-email", json={"email": "ghost@example.com", "code": "123456"}
        )
        assert response.status_code == 400
        assert_error(response.json(), "invalid_code")

    @pytest.mark.parametrize("code", ["12345", "1234567", "abcdef", "12 456", ""])
    def test_code_must_be_six_digits(self, client: TestClient, code: str) -> None:
        response = client.post(f"{API}/verify-email", json={"email": NEW_EMAIL, "code": code})
        assert response.status_code == 422

    def test_code_is_stored_only_as_a_hash(
        self, client: TestClient, db_session: Session, outbox: FakeEmailSender
    ) -> None:
        _register(client)
        row = db_session.scalars(select(EmailCode)).one()
        assert outbox.last.code not in row.code_hash
        assert len(row.code_hash) == 64
        assert outbox.last.code not in repr(row)

    def test_urdu_email(self, client: TestClient, outbox: FakeEmailSender) -> None:
        _register(client, language="urdu")
        assert "تصدیقی کوڈ" in outbox.last.subject
        assert "السلام علیکم" in outbox.last.body

    def test_english_email(self, client: TestClient, outbox: FakeEmailSender) -> None:
        _register(client, language="english")
        assert outbox.last.subject.startswith("MathMentor AI: your verification code")
        assert "valid for 10 minutes" in outbox.last.body


# ------------------------------------------------------------------ register again / login


class TestRegisterAndLogin:
    def test_verified_email_cannot_be_registered_again(
        self, client: TestClient, user: User, outbox: FakeEmailSender
    ) -> None:
        response = _register(client, email=EMAIL)
        assert response.status_code == 409
        assert outbox.sent == []

    def test_unverified_signup_can_be_taken_over_by_the_real_owner(
        self, client: TestClient, db_session: Session, outbox: FakeEmailSender
    ) -> None:
        _register(client, name="Fake Person", password="fake-pass-1")
        _age_codes(db_session)
        assert _register(client, name="Real Owner").status_code == 201
        user = _user(db_session)
        assert user.name == "Real Owner"
        assert verify_password(PASSWORD, user.password_hash)
        assert len(outbox.sent) == 2
        # Only the newest code works.
        old = client.post(
            f"{API}/verify-email", json={"email": NEW_EMAIL, "code": outbox.sent[0].code}
        )
        if outbox.sent[0].code != outbox.sent[1].code:
            assert old.status_code == 400

    def test_registering_twice_quickly_is_429(
        self, client: TestClient, db_session: Session, outbox: FakeEmailSender
    ) -> None:
        _register(client)
        response = _register(client, name="Another Name")
        assert response.status_code == 429
        assert_error(response.json(), "too_many_code_requests")
        assert int(response.headers["Retry-After"]) > 0
        assert _user(db_session).name == "Sana Ahmed"  # nothing changed
        assert len(outbox.sent) == 1

    def test_unverified_login_is_403_and_resends_a_code(
        self, client: TestClient, db_session: Session, outbox: FakeEmailSender
    ) -> None:
        _register(client)
        _age_codes(db_session)
        response = client.post(
            f"{API}/login", json={"email": NEW_EMAIL, "password": PASSWORD, "language": "english"}
        )
        assert response.status_code == 403
        assert_error(response.json(), "email_not_verified")
        assert len(outbox.sent) == 2
        assert "verification code" in outbox.last.subject

        # Straight away again: still 403, but no extra email (the last code still works).
        again = client.post(f"{API}/login", json={"email": NEW_EMAIL, "password": PASSWORD})
        assert again.status_code == 403
        assert len(outbox.sent) == 2

    def test_unverified_login_with_wrong_password_is_401_without_email(
        self, client: TestClient, outbox: FakeEmailSender
    ) -> None:
        _register(client)
        response = client.post(f"{API}/login", json={"email": NEW_EMAIL, "password": "wrong-1"})
        assert response.status_code == 401
        assert len(outbox.sent) == 1

    def test_email_failure_keeps_nothing(
        self, client: TestClient, db_session: Session, outbox: FakeEmailSender, monkeypatch: Any
    ) -> None:
        def broken(*_: object) -> None:
            raise EmailUnavailableError("down")

        monkeypatch.setattr(outbox, "send", broken)
        response = _register(client)
        assert response.status_code == 503
        assert_error(response.json(), "email_unavailable")
        assert UserRepository(db_session).get_by_email(NEW_EMAIL) is None
        assert db_session.scalars(select(EmailCode)).all() == []


# ------------------------------------------------------------------ resend


class TestResend:
    def test_resend_sends_a_new_code_and_old_one_stops_working(
        self, client: TestClient, db_session: Session, outbox: FakeEmailSender
    ) -> None:
        _register(client)
        _age_codes(db_session)
        response = client.post(f"{API}/resend-verification", json={"email": NEW_EMAIL})
        assert response.status_code == 202
        assert response.json()["resend_after_seconds"] == 60
        assert len(outbox.sent) == 2
        first, second = outbox.sent[0].code, outbox.sent[1].code
        if first != second:
            old = client.post(f"{API}/verify-email", json={"email": NEW_EMAIL, "code": first})
            assert old.status_code == 400
        ok = client.post(f"{API}/verify-email", json={"email": NEW_EMAIL, "code": second})
        assert ok.status_code == 200

    def test_resend_too_soon_is_429(self, client: TestClient, outbox: FakeEmailSender) -> None:
        _register(client)
        response = client.post(f"{API}/resend-verification", json={"email": NEW_EMAIL})
        assert response.status_code == 429
        assert len(outbox.sent) == 1

    @pytest.mark.parametrize("email", [EMAIL, "ghost@example.com"])
    def test_verified_or_unknown_email_gets_the_same_answer_and_no_email(
        self, client: TestClient, user: User, outbox: FakeEmailSender, email: str
    ) -> None:
        response = client.post(f"{API}/resend-verification", json={"email": email})
        assert response.status_code == 202
        assert response.json()["message"].startswith("If this email has an account")
        assert outbox.sent == []

    def test_hourly_limit(
        self, client: TestClient, db_session: Session, outbox: FakeEmailSender
    ) -> None:
        _register(client)
        for _ in range(4):
            _age_codes(db_session, seconds=61)
            assert (
                client.post(f"{API}/resend-verification", json={"email": NEW_EMAIL}).status_code
                == 202
            )
        _age_codes(db_session, seconds=61)
        response = client.post(f"{API}/resend-verification", json={"email": NEW_EMAIL})
        assert response.status_code == 429
        assert int(response.headers["Retry-After"]) > 60
        assert len(outbox.sent) == 5


# ------------------------------------------------------------------ forgot / reset password


class TestForgotPassword:
    def test_full_reset_flow(
        self, client: TestClient, user: User, db_session: Session, outbox: FakeEmailSender
    ) -> None:
        response = client.post(
            f"{API}/forgot-password", json={"email": EMAIL.upper(), "language": "english"}
        )
        assert response.status_code == 202
        assert "password reset code" in outbox.last.subject
        code = outbox.last.code

        response = client.post(
            f"{API}/reset-password",
            json={"email": EMAIL, "code": code, "new_password": NEW_PASSWORD},
        )
        assert response.status_code == 200
        assert "access_token" in response.json()

        old = client.post(f"{API}/login", json={"email": EMAIL, "password": PASSWORD})
        assert old.status_code == 401
        new = client.post(f"{API}/login", json={"email": EMAIL, "password": NEW_PASSWORD})
        assert new.status_code == 200

    def test_unknown_email_gets_the_same_answer(
        self, client: TestClient, outbox: FakeEmailSender
    ) -> None:
        response = client.post(f"{API}/forgot-password", json={"email": "ghost@example.com"})
        assert response.status_code == 202
        assert outbox.sent == []

    def test_reset_also_verifies_the_email(
        self, client: TestClient, db_session: Session, outbox: FakeEmailSender
    ) -> None:
        _register(client)
        client.post(f"{API}/forgot-password", json={"email": NEW_EMAIL})
        response = client.post(
            f"{API}/reset-password",
            json={"email": NEW_EMAIL, "code": outbox.last.code, "new_password": NEW_PASSWORD},
        )
        assert response.status_code == 200
        assert _user(db_session).email_verified is True

    def test_verification_code_cannot_reset_a_password(
        self, client: TestClient, outbox: FakeEmailSender
    ) -> None:
        _register(client)
        response = client.post(
            f"{API}/reset-password",
            json={"email": NEW_EMAIL, "code": outbox.last.code, "new_password": NEW_PASSWORD},
        )
        assert response.status_code == 400

    def test_weak_new_password_is_422(
        self, client: TestClient, user: User, outbox: FakeEmailSender
    ) -> None:
        client.post(f"{API}/forgot-password", json={"email": EMAIL})
        response = client.post(
            f"{API}/reset-password",
            json={"email": EMAIL, "code": outbox.last.code, "new_password": "password"},
        )
        assert response.status_code == 422

    def test_reset_unblocks_a_rate_limited_login(
        self, client: TestClient, user: User, outbox: FakeEmailSender
    ) -> None:
        for _ in range(5):
            client.post(f"{API}/login", json={"email": EMAIL, "password": "wrong-pass-1"})
        blocked = client.post(f"{API}/login", json={"email": EMAIL, "password": PASSWORD})
        assert blocked.status_code == 429

        client.post(f"{API}/forgot-password", json={"email": EMAIL})
        client.post(
            f"{API}/reset-password",
            json={"email": EMAIL, "code": outbox.last.code, "new_password": NEW_PASSWORD},
        )
        response = client.post(f"{API}/login", json={"email": EMAIL, "password": NEW_PASSWORD})
        assert response.status_code == 200

    def test_inactive_account_gets_no_email(
        self, client: TestClient, user: User, db_session: Session, outbox: FakeEmailSender
    ) -> None:
        user.is_active = False
        db_session.flush()
        response = client.post(f"{API}/forgot-password", json={"email": EMAIL})
        assert response.status_code == 202
        assert outbox.sent == []
