"""Solver chapter check: unit lookup, prompt, Gemini parsing and the fail-open decision."""

import json
from typing import Any

import pytest

from app.core.errors import QuestionNotInChapterError
from app.schemas.solver_schemas import SolverRequest
from app.services.ai.chapter_check import (
    CHAPTER_CHECK_SYSTEM_PROMPT,
    HSC_I_UNITS,
    ChapterCheckPrompt,
    build_chapter_check_prompt,
    unit_by_number,
    unit_for_chapter,
)
from app.services.tutor.solver_service import SolverService
from tests.fakes import FakeGenerate, api_error, make_gemini, make_settings, solution_json


def _check(is_math: bool = True, belongs: bool = True, best: Any = None) -> str:
    return json.dumps({"is_math": is_math, "belongs_to_chapter": belongs, "best_unit": best})


def _service(fake: FakeGenerate, **overrides: Any) -> SolverService:
    settings = {"gemini_max_retries": 0, "solver_chapter_check": True} | overrides
    return SolverService(make_gemini(fake, **settings), make_settings(**settings))


# ------------------------------------------------------------------ unit lookup


def test_twelve_units_in_order() -> None:
    assert [u.number for u in HSC_I_UNITS] == list(range(1, 13))


@pytest.mark.parametrize(
    ("chapter", "number"),
    [
        ("Complex Numbers", 1),
        ("  complex   numbers ", 1),
        ("Matrices & Determinants", 2),
        ("matrices and determinants", None),  # "&" vs "and" is not guessed
        ("Unit 3: Vectors", 3),
        ("unit 12", 12),
        ("Linear Programming", 9),
        ("Binomial", 7),  # part of a title
        ("Quadratic Equations", None),  # not an HSC-I unit title
        ("Unit 13", None),
        ("", None),
    ],
)
def test_unit_for_chapter(chapter: str, number: int | None) -> None:
    unit = unit_for_chapter(chapter)
    assert (unit.number if unit else None) == number


def test_unit_by_number() -> None:
    assert unit_by_number(5) is HSC_I_UNITS[4]
    assert unit_by_number(0) is None
    assert unit_by_number(None) is None


def test_prompt_names_the_unit_and_lists_every_unit() -> None:
    text = build_chapter_check_prompt(ChapterCheckPrompt(chapter="Vectors", question="Q?"))
    assert text.startswith("Chosen unit: Unit 3: Vectors")
    assert text.endswith("Q?")
    unknown = build_chapter_check_prompt(ChapterCheckPrompt(chapter="Algebra", question="Q"))
    assert "Chosen unit: Algebra" in unknown
    for unit in HSC_I_UNITS:
        assert f"Unit {unit.number}: {unit.title}" in CHAPTER_CHECK_SYSTEM_PROMPT
    assert "never solve" in CHAPTER_CHECK_SYSTEM_PROMPT


def test_prompt_has_no_personal_fields() -> None:
    with pytest.raises(ValueError, match="Extra inputs"):
        ChapterCheckPrompt(chapter="Vectors", question="Q", email="a@b.co")  # type: ignore[call-arg]


# ------------------------------------------------------------------ Gemini call


async def test_check_uses_light_model_and_scrubs_contact_details() -> None:
    fake = FakeGenerate(_check(best=1))
    gemini = make_gemini(fake, gemini_max_retries=0)
    result = await gemini.check_chapter(
        chapter="Complex Numbers", question="Solve z^2 = -4, mail me at sana@example.com"
    )
    assert result is not None and result.best_unit == 1
    assert fake.calls[0]["model"] == "gemini-3.1-flash-lite"
    assert "sana@example.com" not in fake.sent_text()


async def test_check_falls_back_to_the_primary_model() -> None:
    fake = FakeGenerate(api_error(404), _check(best=2))
    result = await make_gemini(fake, gemini_max_retries=0).check_chapter(chapter="X", question="Y")
    assert result is not None and result.best_unit == 2
    assert [c["model"] for c in fake.calls] == ["gemini-3.1-flash-lite", "gemini-3.5-flash"]


async def test_unreadable_check_answer_is_none() -> None:
    fake = FakeGenerate("I think it is unit 3")
    assert await make_gemini(fake).check_chapter(chapter="X", question="Y") is None
    fake = FakeGenerate('```json\n{"is_math": "maybe"}\n```')
    assert await make_gemini(fake).check_chapter(chapter="X", question="Y") is None


# ------------------------------------------------------------------ decision


async def test_clear_mismatch_is_rejected() -> None:
    service = _service(FakeGenerate(_check(belongs=False, best=6)))
    with pytest.raises(QuestionNotInChapterError) as caught:
        await service.check_chapter("Vectors", "How many ways can 5 boys sit in a row?")
    assert caught.value.suggested_unit == 6
    assert caught.value.is_math is True
    assert caught.value.status_code == 422


async def test_not_maths_is_rejected() -> None:
    service = _service(FakeGenerate(_check(is_math=False, belongs=False)))
    with pytest.raises(QuestionNotInChapterError) as caught:
        await service.check_chapter("Vectors", "Write an essay on my best friend")
    assert caught.value.is_math is False
    assert caught.value.suggested_unit is None
    assert caught.value.details == [{"is_math": False, "suggested_unit": None}]


@pytest.mark.parametrize(
    "answer",
    [
        _check(belongs=True, best=3),  # fits
        _check(belongs=False, best=3),  # "no" but points at the chosen unit itself
        _check(belongs=False, best=None),  # "no" without a better unit
        _check(belongs=False, best=42),  # nonsense unit
        "not json at all",  # unreadable
    ],
)
async def test_unsure_answers_let_the_solve_go_on(answer: str) -> None:
    await _service(FakeGenerate(answer)).check_chapter("Unit 3: Vectors", "Find a . b")


@pytest.mark.parametrize("failure", [api_error(500), api_error(429), 5.0])
async def test_check_failures_never_block(failure: object) -> None:
    service = _service(FakeGenerate(failure), solver_chapter_check_seconds=0.2)
    await service.check_chapter("Vectors", "Find a . b")


async def test_unknown_chosen_chapter_with_a_clear_other_unit_is_rejected() -> None:
    service = _service(FakeGenerate(_check(belongs=False, best=2)))
    with pytest.raises(QuestionNotInChapterError):
        await service.check_chapter("Some old chapter", "Find the inverse of [[1,2],[3,4]]")


async def test_solve_runs_the_check_first_and_stops_on_mismatch() -> None:
    fake = FakeGenerate(_check(belongs=False, best=9), solution_json())
    request = SolverRequest(chapter_name="Vectors", question="Maximise z = 3x + 2y")
    with pytest.raises(QuestionNotInChapterError):
        await _service(fake).solve_question(request)
    assert len(fake.calls) == 1


async def test_check_can_be_switched_off() -> None:
    fake = FakeGenerate(solution_json())
    request = SolverRequest(chapter_name="Vectors", question="Solve x^2 - 5x + 6 = 0")
    await _service(fake, solver_chapter_check=False).solve_question(request)
    assert len(fake.calls) == 1
