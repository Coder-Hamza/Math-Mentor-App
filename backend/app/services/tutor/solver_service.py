"""Smart Question Solver: chapter + question (+ book answer) -> Gemini -> SymPy -> response.

* Gemini returns structured JSON; ``render_solution`` turns it into the textbook text pattern
  (Sawal / Diya hua / Poochha gaya / Hal / Qadam n / Jawab / Exam Tip), and
  ``render_exam_answer`` into the board-exam answer sheet write-up (``exam_answer``).
* ``sympy_verified``: SymPy checks the claims Gemini lists (e.g. the answer substituted back
  into the equation), using the same rules as the tutor (``summarize``).
* ``answer_verified``: True only when the student gave the book's answer AND our answer is
  equivalent to it — by SymPy where both are mathematical (labels, ±, i, √, rounding are
  understood), otherwise by close text similarity.
* Time: Gemini gets ``solver - sympy`` seconds (40 s by default); SymPy work gets
  ``sympy_timeout_seconds``. The endpoint therefore finishes within ~45 s.

* Chapter check: before solving, the light model says whether the question is maths and
  belongs to the chosen chapter. A clear "no" raises ``QuestionNotInChapterError`` (422);
  an unsure answer, an unreadable one, or any failure of the check lets the solve go on.

Privacy: the service never receives the user — only what the student typed, scrubbed of
contact details in ``GeminiService.solve_question``.
"""

import asyncio
import logging
from collections.abc import Sequence
from dataclasses import dataclass
from typing import Final

from app.core.config import Settings, get_settings
from app.core.errors import QuestionNotInChapterError
from app.schemas.ai_schemas import Language, MathCheck, VerificationStatus
from app.schemas.solver_schemas import (
    GeminiSolverAnswer,
    SolverDifficulty,
    SolverRequest,
    SolverResponse,
    SolverStep,
)
from app.services import messages
from app.services.ai.chapter_check import unit_by_number, unit_for_chapter
from app.services.ai.errors import AIServiceError, AITimeoutError
from app.services.ai.gemini_service import GeminiService
from app.services.ai.solver_prompts import render_exam_answer, render_solution
from app.services.mathematics.verifier import verify_identity
from app.services.messages import LocalizedText, localize
from app.services.practice.answer_matching import evaluate_text_answer
from app.services.tutor.tutor_service import MAX_CHECKS, VerificationSummary, summarize

logger = logging.getLogger(__name__)

WARNING_BOOK_MISMATCH: Final = messages.SOLVER_BOOK_MISMATCH
WARNING_SYMPY_FAILED: Final = messages.SOLVER_SYMPY_FAILED
WARNING_UNSTRUCTURED: Final = messages.SOLVER_UNSTRUCTURED
WARNING_CHECK_TIMEOUT: Final = messages.SOLVER_CHECK_TIMEOUT
UNSTRUCTURED_TIP: Final = messages.SOLVER_UNSTRUCTURED_TIP


@dataclass(frozen=True)
class _Checks:
    sympy: VerificationSummary
    book_match: bool
    timed_out: bool = False


def _verify_claims(checks: Sequence[MathCheck]) -> VerificationSummary:
    return summarize([verify_identity(c.lhs, c.rhs) for c in checks])


def answers_match(our_answer: str, book_answer: str) -> bool:
    """Is our final answer the same as the book's? SymPy first, text similarity otherwise."""
    return evaluate_text_answer(correct_answer=book_answer, student_answer=our_answer).is_correct


def _run_checks(answer: GeminiSolverAnswer, book_answer: str | None) -> _Checks:
    sympy = _verify_claims(answer.checks[:MAX_CHECKS])
    match = bool(book_answer) and answers_match(answer.final_answer, book_answer or "")
    return _Checks(sympy=sympy, book_match=match)


def _warning(checks: _Checks, book_answer: str | None, language: Language) -> str | None:
    parts: list[LocalizedText] = []
    if book_answer and not checks.book_match:
        parts.append(WARNING_BOOK_MISMATCH)
    if checks.timed_out:
        parts.append(WARNING_CHECK_TIMEOUT)
    elif checks.sympy.status is VerificationStatus.FAILED:
        parts.append(WARNING_SYMPY_FAILED)
    return " ".join(localize(part, language) for part in parts) or None


class SolverService:
    def __init__(self, gemini: GeminiService, settings: Settings | None = None) -> None:
        self._gemini = gemini
        self._settings = settings or get_settings()

    async def solve_question(self, request: SolverRequest) -> SolverResponse:
        if self._settings.solver_chapter_check:
            await self.check_chapter(request.chapter_name, request.question)
        try:
            async with asyncio.timeout(self._settings.solver_gemini_budget_seconds):
                result = await self._gemini.solve_question(
                    chapter=request.chapter_name,
                    question=request.question,
                    book_answer=request.book_answer,
                    grade_level=request.grade_level,
                    language=request.language,
                )
        except TimeoutError:
            raise AITimeoutError() from None

        if result.answer is None:
            logger.info("Solver answer unstructured (model=%s)", result.model)
            return self._unstructured(request, result.raw_text)

        answer = result.answer
        logger.info(
            "Solver answer received: model=%s steps=%d checks=%d book_answer=%s",
            result.model,
            len(answer.steps),
            len(answer.checks),
            request.book_answer is not None,
        )
        checks = await self._check(answer, request.book_answer)
        return SolverResponse(
            question=request.question,
            chapter=request.chapter_name,
            solution=render_solution(answer, request.language),
            steps=[
                SolverStep(
                    step_number=number,
                    title=step.title,
                    explanation=step.explanation,
                    formula_used=step.formula_used or None,
                    calculation=step.calculation or None,
                )
                for number, step in enumerate(answer.steps, start=1)
            ],
            method_used=answer.method_used,
            formulas_applied=answer.formulas_applied,
            key_concepts=answer.key_concepts,
            answer_verified=checks.book_match,
            book_answer=request.book_answer,
            our_answer=answer.final_answer,
            sympy_verified=checks.sympy.verified,
            difficulty_level=answer.difficulty_level,
            pro_tip=answer.exam_tip,
            exam_answer=render_exam_answer(answer, request.question),
            warning=_warning(checks, request.book_answer, request.language),
        )

    async def check_chapter(self, chapter: str, question: str) -> None:
        """Raise ``QuestionNotInChapterError`` only for a clear mismatch; never fail otherwise."""
        try:
            async with asyncio.timeout(self._settings.solver_chapter_check_seconds):
                result = await self._gemini.check_chapter(chapter=chapter, question=question)
        except (AIServiceError, TimeoutError) as exc:
            logger.warning("Chapter check skipped: %s", type(exc).__name__)
            return
        if result is None:
            return
        if not result.is_math:
            logger.info("Solver question rejected: not mathematics")
            raise QuestionNotInChapterError(is_math=False, suggested_unit=None)
        chosen = unit_for_chapter(chapter)
        best = unit_by_number(result.best_unit)
        # A "no" counts only with a real, different unit to point to.
        if not result.belongs_to_chapter and best is not None and best != chosen:
            logger.info(
                "Solver question rejected: chosen unit %s, belongs to unit %d",
                chosen.number if chosen else "?",
                best.number,
            )
            raise QuestionNotInChapterError(is_math=True, suggested_unit=best.number)

    async def _check(self, answer: GeminiSolverAnswer, book_answer: str | None) -> _Checks:
        try:
            async with asyncio.timeout(self._settings.sympy_timeout_seconds):
                checks = await asyncio.to_thread(_run_checks, answer, book_answer)
        except TimeoutError:
            logger.warning("Solver verification timed out")
            return _Checks(sympy=summarize([]), book_match=False, timed_out=True)
        if checks.sympy.status is VerificationStatus.FAILED:
            logger.info("SymPy rejected a solver claim")
        return checks

    @staticmethod
    def _unstructured(request: SolverRequest, raw_text: str) -> SolverResponse:
        """Gemini ignored the JSON format: still show its text, clearly unverified."""
        return SolverResponse(
            question=request.question,
            chapter=request.chapter_name,
            solution=raw_text,
            steps=[],
            method_used="",
            formulas_applied=[],
            key_concepts=[],
            answer_verified=False,
            book_answer=request.book_answer,
            our_answer="",
            sympy_verified=False,
            difficulty_level=SolverDifficulty.MEDIUM,
            pro_tip=localize(UNSTRUCTURED_TIP, request.language),
            exam_answer="",
            warning=localize(WARNING_UNSTRUCTURED, request.language),
        )
