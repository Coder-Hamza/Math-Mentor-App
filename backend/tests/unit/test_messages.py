"""Student-facing server texts in the three app languages (English, Urdu, Roman Urdu)."""

from collections.abc import Mapping

import pytest

from app.schemas.ai_schemas import Language
from app.schemas.solver_schemas import GeminiSolverAnswer
from app.services import messages
from app.services.ai.prompts import TutorPrompt, build_prompt
from app.services.ai.solver_prompts import SolverPrompt, build_solver_prompt, render_solution
from app.services.messages import SOLUTION_HEADINGS, localize, localize_optional
from app.services.practice.practice_service import get_encouragement
from tests.fakes import GOOD_SOLUTION


def _all_texts() -> list[tuple[str, Mapping[Language, str]]]:
    return [
        (name, value)
        for name, value in vars(messages).items()
        if name.isupper() and name != "SOLUTION_HEADINGS"
    ]


def test_there_are_texts_to_check() -> None:
    assert len(_all_texts()) >= 13


@pytest.mark.parametrize(("name", "text"), _all_texts())
def test_every_text_exists_in_every_language(name: str, text: Mapping[Language, str]) -> None:
    assert set(text) == set(Language), name
    assert all(value.strip() for value in text.values()), name
    assert len(set(text.values())) == len(Language), f"{name}: languages must differ"


def _is_urdu(ch: str) -> bool:
    return 0x0600 <= ord(ch) <= 0x06FF  # the Arabic block, used by Urdu


def test_urdu_texts_are_in_urdu_script() -> None:
    for name, text in _all_texts():
        assert any(_is_urdu(ch) for ch in text[Language.URDU]), name
        assert not any(_is_urdu(ch) for ch in text[Language.ENGLISH]), name


def test_headings_exist_in_every_language_with_the_same_keys() -> None:
    assert set(SOLUTION_HEADINGS) == set(Language)
    keys = set(SOLUTION_HEADINGS[Language.ENGLISH])
    assert all(set(headings) == keys for headings in SOLUTION_HEADINGS.values())


def test_localize() -> None:
    assert localize(messages.ENCOURAGE_CORRECT, Language.URDU) == "بالکل درست! بہت اچھے! ✅"
    assert localize_optional(None, Language.ENGLISH) is None
    assert (
        localize_optional(messages.TUTOR_FAILED, Language.ENGLISH)
        == (messages.TUTOR_FAILED[Language.ENGLISH])
    )


@pytest.mark.parametrize(
    ("language", "is_correct", "streak", "message"),
    [
        (Language.ENGLISH, True, 1, "Absolutely right! Great job! ✅"),
        (Language.ENGLISH, True, 4, "Well done! 4 correct in a row! 🔥"),
        (Language.ENGLISH, False, 0, "No worries, try again 💪"),
        (Language.ENGLISH, False, 5, "Don't give up! You'll get the next one 🌟"),
        (Language.URDU, True, 3, "شاباش! 3 سوال لگاتار درست! 🔥"),
        (Language.URDU, False, 0, "کوئی بات نہیں، دوبارہ کوشش کرو 💪"),
    ],
)
def test_encouragement_in_other_languages(
    language: Language, is_correct: bool, streak: int, message: str
) -> None:
    assert get_encouragement(is_correct, streak, language) == message


def test_tutor_prompt_asks_for_urdu_script() -> None:
    text = build_prompt(TutorPrompt(question="q", topic="t", unit="u", language=Language.URDU))
    assert "in Urdu script (not Roman Urdu)" in text
    assert "Western digits" in text


def test_solver_prompt_asks_for_urdu_script() -> None:
    text = build_solver_prompt(SolverPrompt(chapter="c", question="q", language=Language.URDU))
    assert "in Urdu script (not Roman Urdu)" in text
    assert "exam_solution and checks stay in English" in text


def test_render_solution_in_english() -> None:
    text = render_solution(GeminiSolverAnswer.model_validate(GOOD_SOLUTION), Language.ENGLISH)
    for line in ("Question: ", "Given:", "To Find/Prove:", "Solution:", "Step 1: ", "Answer: "):
        assert line in text
    assert "Sawal" not in text
    assert "Qadam" not in text


def test_render_solution_in_urdu() -> None:
    text = render_solution(GeminiSolverAnswer.model_validate(GOOD_SOLUTION), Language.URDU)
    assert text.startswith("سوال: ")
    assert "قدم 1: " in text
    assert "جواب: x = 2, x = 3" in text  # the maths itself is never translated
    assert "امتحانی ٹپ: " in text
