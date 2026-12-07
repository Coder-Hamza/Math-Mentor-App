"""ORM models. Importing this package registers every table on ``Base.metadata``."""

from app.models.email_code import CodePurpose, EmailCode
from app.models.enums import Difficulty, QuestionType
from app.models.formula import Formula
from app.models.login_failure import LoginFailure
from app.models.practice_attempt import PracticeAttempt
from app.models.practice_question import PracticeQuestion
from app.models.student_progress import StudentProgress
from app.models.topic import Topic
from app.models.unit import Unit
from app.models.user import User

__all__ = [
    "CodePurpose",
    "Difficulty",
    "EmailCode",
    "Formula",
    "LoginFailure",
    "PracticeAttempt",
    "PracticeQuestion",
    "QuestionType",
    "StudentProgress",
    "Topic",
    "Unit",
    "User",
]
