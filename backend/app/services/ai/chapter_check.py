"""Does a solver question belong to the chapter the student picked?

Before solving, the server asks the light Gemini model (the fallback, which has its own free
quota) one short question: is this maths, and which HSC-I unit does it belong to? Only a
CLEAR mismatch blocks the solve (``QuestionNotInChapterError``); anything unsure, and any
failure of the check itself, lets the solve go ahead.

The unit list lives here (not in the database) so the check needs no DB session and the
prompt is the same on every deployment. It mirrors syllabus/chapters/units.json.
"""

import re
from dataclasses import dataclass
from typing import Final

from pydantic import BaseModel, ConfigDict, Field


@dataclass(frozen=True)
class SyllabusUnit:
    number: int
    title: str
    covers: str


HSC_I_UNITS: Final[tuple[SyllabusUnit, ...]] = (
    SyllabusUnit(
        1,
        "Complex Numbers",
        "the imaginary unit i, algebra of complex numbers, conjugate, modulus, Argand "
        "diagram, polar form, equations over the complex numbers",
    ),
    SyllabusUnit(
        2,
        "Matrices & Determinants",
        "types and algebra of matrices, determinants and their properties, adjoint, "
        "inverse, solving systems of linear equations (Cramer's rule, matrix inversion)",
    ),
    SyllabusUnit(
        3,
        "Vectors",
        "vectors in the plane and space, unit vectors, direction cosines, dot and cross "
        "products, scalar triple product, work, moment, area and volume with vectors",
    ),
    SyllabusUnit(
        4,
        "Sequences & Series",
        "sequences, arithmetic, geometric and harmonic progressions, their means and sums, "
        "infinite geometric series, A.M./G.M./H.M. relations",
    ),
    SyllabusUnit(
        5,
        "Miscellaneous Series",
        "sigma notation, sums of n, n^2, n^3, arithmetico-geometric series, method of differences",
    ),
    SyllabusUnit(
        6,
        "Permutation, Combination & Probability",
        "factorials, counting principle, permutations (linear, circular, with repetition), "
        "combinations nCr, probability with addition and multiplication laws",
    ),
    SyllabusUnit(
        7,
        "Mathematical Induction & Binomial Theorem",
        "proof by mathematical induction, binomial theorem, general and middle terms, "
        "binomial series for any index",
    ),
    SyllabusUnit(
        8,
        "Functions & Graphs",
        "functions, domain and range, types of functions, composite and inverse functions, "
        "graphs of linear, quadratic and modulus functions",
    ),
    SyllabusUnit(
        9,
        "Linear Programming",
        "linear inequalities in two variables, feasible region, objective function, "
        "corner-point method, maximise/minimise",
    ),
    SyllabusUnit(
        10,
        "Trigonometric Identities of Sum and Difference of Angles",
        "fundamental law of trigonometry, sin/cos/tan of (A ± B), double and half angle "
        "identities, product-to-sum and sum-to-product formulas",
    ),
    SyllabusUnit(
        11,
        "Application of Trigonometry",
        "solving right and oblique triangles, law of sines, cosines and tangents, "
        "half-angle formulas, area of a triangle, circum-, in- and escribed circles",
    ),
    SyllabusUnit(
        12,
        "Graphs of Trigonometric and Inverse Trigonometric Functions and Solution of "
        "Trigonometric Equations",
        "domain, range, period and graphs of trig functions, inverse trig functions and "
        "principal values, general solutions of trigonometric equations",
    ),
)

_UNIT_PREFIX: Final = re.compile(r"^\s*unit\s*(\d{1,2})\b", re.IGNORECASE)


def _key(text: str) -> str:
    return re.sub(r"[^a-z0-9]+", " ", text.lower()).strip()


_BY_TITLE: Final = {_key(unit.title): unit for unit in HSC_I_UNITS}


def unit_for_chapter(chapter: str) -> SyllabusUnit | None:
    """The syllabus unit a chapter name means ("Vectors", "Unit 3: Vectors", "unit 3")."""
    match = _UNIT_PREFIX.match(chapter)
    if match:
        number = int(match.group(1))
        return next((u for u in HSC_I_UNITS if u.number == number), None)
    key = _key(chapter)
    if key in _BY_TITLE:
        return _BY_TITLE[key]
    return next((u for u in HSC_I_UNITS if key and key in _key(u.title)), None)


def unit_by_number(number: int | None) -> SyllabusUnit | None:
    return next((u for u in HSC_I_UNITS if u.number == number), None)


CHAPTER_CHECK_SYSTEM_PROMPT: Final = (
    "You sort Class 11 (HSC-I, Sindh Board, Pakistan) mathematics questions into textbook "
    "units. You never solve the question. The question may be in English, Urdu or Roman "
    "Urdu.\n\nThe units:\n"
    + "\n".join(f"Unit {u.number}: {u.title} — {u.covers}" for u in HSC_I_UNITS)
    + """

Return ONLY a JSON object:
  "is_math": false only if the text is not a mathematics question at all (e.g. history, \
chit-chat, a request to write an essay); true otherwise.
  "belongs_to_chapter": true if the question can reasonably be asked in the chosen unit. \
Questions often mix topics (e.g. complex numbers inside a matrix, an AP inside an \
induction proof): if the chosen unit is a reasonable home for it, or you are unsure, \
answer true. Answer false ONLY when the question clearly and only belongs to a different \
unit.
  "best_unit": the number (1-12) of the unit the question belongs to most, or null.
"""
)


class ChapterCheckPrompt(BaseModel):
    """Everything sent to Gemini for the check. No personal fields by construction."""

    model_config = ConfigDict(extra="forbid", frozen=True)

    chapter: str
    question: str


def build_chapter_check_prompt(prompt: ChapterCheckPrompt) -> str:
    unit = unit_for_chapter(prompt.chapter)
    chosen = f"Unit {unit.number}: {unit.title}" if unit else prompt.chapter
    return f"Chosen unit: {chosen}\n\nQuestion:\n{prompt.question}"


class GeminiChapterCheck(BaseModel):
    """The JSON Gemini returns for the check."""

    model_config = ConfigDict(extra="ignore")

    is_math: bool = True
    belongs_to_chapter: bool = True
    best_unit: int | None = Field(default=None)
