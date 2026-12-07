"""POST /api/v1/solver/solve — success, book-answer checks, auth, validation, AI failures."""

import json
from collections.abc import Callable
from typing import Any

import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient

from app.api.routes.solver import get_solver_service
from app.schemas.solver_schemas import SolverResponse
from app.services.ai.gemini_service import get_gemini_service
from app.services.tutor.solver_service import SolverService
from tests.api.conftest import assert_error
from tests.fakes import FakeGenerate, api_error, make_gemini, make_settings, solution_json

pytestmark = pytest.mark.integration

SOLVE = "/api/v1/solver/solve"


@pytest.fixture
def use_gemini(app: FastAPI) -> Callable[..., FakeGenerate]:
    """Install a fake Gemini transport (the full real pipeline runs, minus the network)."""

    def install(*outcomes: object, **settings: Any) -> FakeGenerate:
        # The chapter check is off unless a test turns it on (solver_chapter_check=True).
        settings = {"gemini_max_retries": 0, "solver_chapter_check": False} | settings
        fake = FakeGenerate(*outcomes)
        service = make_gemini(fake, **settings)
        app.dependency_overrides[get_gemini_service] = lambda: service
        if not settings["solver_chapter_check"]:
            app.dependency_overrides[get_solver_service] = lambda: SolverService(
                service, make_settings(**settings)
            )
        return fake

    return install


def _solve(client: TestClient, headers: dict[str, str], **body: Any) -> Any:
    payload = {"chapter_name": "Quadratic Equations", "question": "Solve x^2 - 5x + 6 = 0"}
    return client.post(SOLVE, json=payload | body, headers=headers)


def test_solve_returns_full_solution(
    client: TestClient, auth_headers: dict[str, str], use_gemini: Callable[..., FakeGenerate]
) -> None:
    use_gemini(solution_json())
    response = _solve(client, auth_headers)

    assert response.status_code == 200
    body = response.json()
    assert set(body) == set(SolverResponse.model_fields)
    assert body["chapter"] == "Quadratic Equations"
    assert body["our_answer"] == "x = 2, x = 3"
    assert body["sympy_verified"] is True
    assert body["answer_verified"] is False
    assert body["book_answer"] is None
    assert len(body["steps"]) == 3
    assert body["steps"][1] == {
        "step_number": 2,
        "title": "Factorise karein",
        "explanation": "Common factors bahar nikalein.",
        "formula_used": "Factorisation: ab = 0 => a = 0 or b = 0",
        "calculation": "(x - 2)(x - 3) = 0",
    }
    assert body["solution"].startswith("Sawal:")
    assert "Jawab: x = 2, x = 3" in body["solution"]
    assert body["pro_tip"]
    assert body["difficulty_level"] == "easy"
    assert body["exam_answer"].startswith("Q. Solve x^2 - 5x + 6 = 0\n\nGiven:")
    assert body["exam_answer"].endswith("Ans: x = 2, x = 3")


def test_matching_book_answer_sets_answer_verified(
    client: TestClient, auth_headers: dict[str, str], use_gemini: Callable[..., FakeGenerate]
) -> None:
    use_gemini(solution_json())
    body = _solve(client, auth_headers, book_answer="x = 3, x = 2").json()
    assert body["answer_verified"] is True
    assert body["book_answer"] == "x = 3, x = 2"
    assert body["warning"] is None


def test_different_book_answer_is_reported(
    client: TestClient, auth_headers: dict[str, str], use_gemini: Callable[..., FakeGenerate]
) -> None:
    use_gemini(solution_json())
    body = _solve(client, auth_headers, book_answer="x = -2, x = -3").json()
    assert body["answer_verified"] is False
    assert "book ke jawab se match nahi" in body["warning"]


def test_empty_book_answer_counts_as_none(
    client: TestClient, auth_headers: dict[str, str], use_gemini: Callable[..., FakeGenerate]
) -> None:
    fake = use_gemini(solution_json())
    body = _solve(client, auth_headers, book_answer="").json()
    assert body["book_answer"] is None
    assert "Book ka jawab" not in fake.sent_text()


def test_requires_login(client: TestClient, use_gemini: Callable[..., FakeGenerate]) -> None:
    fake = use_gemini(solution_json())
    response = _solve(client, {})
    assert response.status_code == 401
    assert_error(response.json(), "not_authenticated")
    assert fake.calls == []


@pytest.mark.parametrize(
    "body",
    [
        {"chapter_name": ""},
        {"question": ""},
        {"question": "q" * 1001},
        {"chapter_name": "c" * 201},
        {"book_answer": "b" * 501},
        {"language": "klingon"},
        {"user_id": 1},
    ],
)
def test_validation_errors(
    client: TestClient,
    auth_headers: dict[str, str],
    use_gemini: Callable[..., FakeGenerate],
    body: dict[str, Any],
) -> None:
    fake = use_gemini(solution_json())
    response = _solve(client, auth_headers, **body)
    assert response.status_code == 422
    assert_error(response.json(), "validation_error")
    assert "q" * 50 not in response.text  # input is never echoed
    assert fake.calls == []


def test_missing_question_is_422(
    client: TestClient, auth_headers: dict[str, str], use_gemini: Callable[..., FakeGenerate]
) -> None:
    use_gemini(solution_json())
    response = client.post(SOLVE, json={"chapter_name": "Vectors"}, headers=auth_headers)
    assert response.status_code == 422


def test_timeout_is_504(
    client: TestClient, auth_headers: dict[str, str], use_gemini: Callable[..., FakeGenerate]
) -> None:
    # The Gemini call's own limit (solver budget = 1.1 - 0.1 s) cuts the hanging request.
    use_gemini(5.0, solver_timeout_seconds=1.1, sympy_timeout_seconds=0.1)
    response = _solve(client, auth_headers)
    assert response.status_code == 504
    assert_error(response.json(), "ai_timeout")


def test_quota_is_429_with_retry_after(
    client: TestClient, auth_headers: dict[str, str], use_gemini: Callable[..., FakeGenerate]
) -> None:
    use_gemini(api_error(429, retry_delay="20s"), gemini_fallback_model=None)
    response = _solve(client, auth_headers)
    assert response.status_code == 429
    assert response.headers["Retry-After"] == "20"
    assert_error(response.json(), "ai_quota_exceeded")


def test_gemini_down_is_503(
    client: TestClient, auth_headers: dict[str, str], use_gemini: Callable[..., FakeGenerate]
) -> None:
    use_gemini(api_error(500))
    response = _solve(client, auth_headers)
    assert response.status_code == 503
    assert_error(response.json(), "ai_unavailable")


def test_no_personal_data_reaches_gemini(
    client: TestClient, auth_headers: dict[str, str], use_gemini: Callable[..., FakeGenerate]
) -> None:
    fake = use_gemini(solution_json())
    _solve(client, auth_headers, question="My email is me@example.com. Solve x + 1 = 2")
    sent = fake.sent_text()
    assert "me@example.com" not in sent
    assert "student@example.com" not in sent  # the logged-in user is never sent


@pytest.mark.parametrize(
    ("language", "first_line", "warning_start"),
    [
        ("english", "Question: ", "Our answer does not match"),
        ("urdu", "سوال: ", "ہمارا جواب"),
        ("urdu_english", "Sawal: ", "Hamara jawab"),
    ],
)
def test_solution_and_warning_follow_the_language(
    client: TestClient,
    auth_headers: dict[str, str],
    use_gemini: Callable[..., FakeGenerate],
    language: str,
    first_line: str,
    warning_start: str,
) -> None:
    use_gemini(solution_json())
    body = _solve(client, auth_headers, language=language, book_answer="x = 9").json()
    assert body["solution"].startswith(first_line)
    assert body["warning"].startswith(warning_start)
    assert body["exam_answer"].startswith("Q. ")  # answer sheets stay in English


# ------------------------------------------------------------------ chapter check


def _check(is_math: bool = True, belongs: bool = True, best: int | None = None) -> str:
    return json.dumps({"is_math": is_math, "belongs_to_chapter": belongs, "best_unit": best})


def test_question_from_another_chapter_is_rejected_before_solving(
    client: TestClient, auth_headers: dict[str, str], use_gemini: Callable[..., FakeGenerate]
) -> None:
    fake = use_gemini(_check(belongs=False, best=3), solver_chapter_check=True)
    response = _solve(
        client,
        auth_headers,
        chapter_name="Complex Numbers",
        question="Find the dot product of 2i + 3j and i - j",
    )
    assert response.status_code == 422
    body = response.json()
    assert_error(body, "question_not_in_chapter")
    assert body["error"]["details"] == [{"is_math": True, "suggested_unit": 3}]
    assert len(fake.calls) == 1  # no solve was spent
    assert fake.calls[0]["model"] == "gemini-3.1-flash-lite"  # the light model checks
    assert "Chosen unit: Unit 1: Complex Numbers" in fake.calls[0]["contents"]


def test_non_maths_question_is_rejected(
    client: TestClient, auth_headers: dict[str, str], use_gemini: Callable[..., FakeGenerate]
) -> None:
    use_gemini(_check(is_math=False), solver_chapter_check=True)
    response = _solve(client, auth_headers, question="Who was the first Mughal emperor?")
    assert response.status_code == 422
    assert response.json()["error"]["details"] == [{"is_math": False, "suggested_unit": None}]


def test_matching_chapter_goes_on_to_solve(
    client: TestClient, auth_headers: dict[str, str], use_gemini: Callable[..., FakeGenerate]
) -> None:
    fake = use_gemini(_check(best=1), solution_json(), solver_chapter_check=True)
    response = _solve(client, auth_headers, chapter_name="Complex Numbers")
    assert response.status_code == 200
    assert len(fake.calls) == 2
    assert fake.calls[1]["model"] == "gemini-3.5-flash"  # the solve uses the primary


def test_a_failed_check_never_blocks_the_solve(
    client: TestClient, auth_headers: dict[str, str], use_gemini: Callable[..., FakeGenerate]
) -> None:
    use_gemini(api_error(500), solution_json(), solver_chapter_check=True)
    response = _solve(client, auth_headers)
    assert response.status_code == 200
