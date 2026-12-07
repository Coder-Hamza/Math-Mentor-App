"""Every text the server shows to a student, in the three app languages.

English, Urdu (Urdu script) and Roman Urdu (``urdu_english``: Urdu in Latin script mixed
with English, the app's original style). Maths stays in standard notation in every
language. A ``LocalizedText`` must have all three; ``localize`` picks one.
"""

from collections.abc import Mapping
from typing import Final

from app.schemas.ai_schemas import Language

type LocalizedText = Mapping[Language, str]


def localize(text: LocalizedText, language: Language) -> str:
    return text[language]


def localize_optional(text: LocalizedText | None, language: Language) -> str | None:
    return None if text is None else text[language]


# ------------------------------------------------------------------ tutor warnings

TUTOR_UNVERIFIABLE: Final[LocalizedText] = {
    Language.ENGLISH: (
        "This answer could not be checked automatically by the math engine. "
        "Please review the steps carefully."
    ),
    Language.URDU: (
        "میتھ انجن اس جواب کو خود بخود چیک نہیں کر سکا۔ براہِ کرم تمام مراحل غور سے دیکھیں۔"
    ),
    Language.URDU_ENGLISH: (
        "Math engine is jawab ko khud check nahi kar saka. Steps dhyan se check karein."
    ),
}
TUTOR_PARTIAL: Final[LocalizedText] = {
    Language.ENGLISH: (
        "Some steps could not be checked automatically by the math engine; "
        "the steps that were checked are correct."
    ),
    Language.URDU: ("کچھ مراحل میتھ انجن خود بخود چیک نہیں کر سکا؛ جو مراحل چیک ہوئے وہ درست ہیں۔"),
    Language.URDU_ENGLISH: (
        "Kuch steps math engine check nahi kar saka; jo steps check hue woh sahi hain."
    ),
}
TUTOR_FAILED: Final[LocalizedText] = {
    Language.ENGLISH: (
        "The math engine found a possible mistake in this answer. "
        "Please double-check the steps with your teacher or textbook."
    ),
    Language.URDU: (
        "میتھ انجن کو اس جواب میں غلطی کا شک ہے۔ "
        "براہِ کرم مراحل اپنے استاد یا کتاب سے دوبارہ ملا لیں۔"
    ),
    Language.URDU_ENGLISH: (
        "Math engine ko is jawab mein ghalti ka shak hai. "
        "Steps apne teacher ya book se dobara check karein."
    ),
}
TUTOR_UNSTRUCTURED: Final[LocalizedText] = {
    Language.ENGLISH: (
        "The tutor's answer was not in the expected format, so it is shown as plain text "
        "and could not be checked by the math engine."
    ),
    Language.URDU: (
        "ٹیوٹر کا جواب درست فارمیٹ میں نہیں آیا، اس لیے سادہ متن دکھایا گیا ہے "
        "اور میتھ انجن اسے چیک نہیں کر سکا۔"
    ),
    Language.URDU_ENGLISH: (
        "Tutor ka jawab sahi format mein nahi aaya, is liye seedha text dikhaya gaya hai "
        "aur math engine check nahi kar saka."
    ),
}
TUTOR_VERIFY_TIMEOUT: Final[LocalizedText] = {
    Language.ENGLISH: (
        "The math engine took too long to check this answer, so it is not verified. "
        "Please review the steps carefully."
    ),
    Language.URDU: (
        "میتھ انجن کو یہ جواب چیک کرنے میں بہت دیر لگی، اس لیے یہ تصدیق شدہ نہیں۔ "
        "براہِ کرم مراحل غور سے دیکھیں۔"
    ),
    Language.URDU_ENGLISH: (
        "Math engine ko check karne mein bohat der lagi, is liye jawab verify nahi hua. "
        "Steps dhyan se check karein."
    ),
}

# ------------------------------------------------------------------ solver warnings

SOLVER_BOOK_MISMATCH: Final[LocalizedText] = {
    Language.ENGLISH: (
        "Our answer does not match the book's answer. Books sometimes have printing "
        "mistakes, so please confirm with your teacher."
    ),
    Language.URDU: (
        "ہمارا جواب کتاب کے جواب سے نہیں ملتا۔ کتاب میں کبھی کبھی چھپائی کی غلطی ہوتی ہے، "
        "اپنے استاد سے ضرور تصدیق کریں۔"
    ),
    Language.URDU_ENGLISH: (
        "Hamara jawab book ke jawab se match nahi karta. Book mein kabhi kabhi print ki "
        "ghalti hoti hai — apne teacher se zaroor confirm karein."
    ),
}
SOLVER_SYMPY_FAILED: Final[LocalizedText] = {
    Language.ENGLISH: (
        "The math engine found a possible mistake in this solution. "
        "Please check the steps carefully."
    ),
    Language.URDU: "میتھ انجن کو اس حل میں غلطی کا شک ہے۔ مراحل غور سے چیک کریں۔",
    Language.URDU_ENGLISH: (
        "Math engine ko is hal mein ghalti ka shak hai. Steps dhyan se check karein."
    ),
}
SOLVER_UNSTRUCTURED: Final[LocalizedText] = {
    Language.ENGLISH: (
        "The answer was not in the expected format, so it is shown as plain text and "
        "could not be checked. Try solving it again."
    ),
    Language.URDU: (
        "اے آئی کا جواب درست فارمیٹ میں نہیں آیا، اس لیے سادہ متن دکھایا گیا ہے اور "
        "چیک نہیں ہو سکا۔ دوبارہ حل کر کے دیکھیں۔"
    ),
    Language.URDU_ENGLISH: (
        "AI ka jawab sahi format mein nahi aaya, is liye seedha text dikhaya gaya hai aur "
        "check nahi ho saka. Dobara solve kar ke dekhein."
    ),
}
SOLVER_CHECK_TIMEOUT: Final[LocalizedText] = {
    Language.ENGLISH: "Checking took too long, so the answer is not verified.",
    Language.URDU: "میتھ انجن کو چیک کرنے میں بہت دیر لگی، اس لیے جواب کی تصدیق نہیں ہوئی۔",
    Language.URDU_ENGLISH: (
        "Math engine ko check karne mein bohat der lagi, is liye jawab verify nahi hua."
    ),
}
SOLVER_UNSTRUCTURED_TIP: Final[LocalizedText] = {
    Language.ENGLISH: (
        "In the board exam write every step and name each formula — steps carry marks too."
    ),
    Language.URDU: (
        "بورڈ کے امتحان میں ہر مرحلہ لکھیں اور فارمولے کا نام ضرور بتائیں — "
        "مراحل کے بھی نمبر ملتے ہیں۔"
    ),
    Language.URDU_ENGLISH: (
        "Board exam mein har step likhein aur formula ka naam zaroor batayein — "
        "steps ke bhi marks milte hain."
    ),
}

# ------------------------------------------------------------------ solver headings
# The textbook pattern: Sawal / Diya hua / Poochha gaya / Hal / Qadam n / Jawab / Exam Tip.

SOLUTION_HEADINGS: Final[Mapping[Language, Mapping[str, str]]] = {
    Language.ENGLISH: {
        "question": "Question",
        "given": "Given",
        "to_find": "To Find/Prove",
        "solution": "Solution",
        "step": "Step",
        "formula": "Formula",
        "answer": "Answer",
        "tip": "Exam Tip",
    },
    Language.URDU: {
        "question": "سوال",
        "given": "دیا ہوا (Given)",
        "to_find": "پوچھا گیا (To Find/Prove)",
        "solution": "حل (Solution)",
        "step": "قدم",
        "formula": "فارمولا",
        "answer": "جواب",
        "tip": "امتحانی ٹپ",
    },
    Language.URDU_ENGLISH: {
        "question": "Sawal",
        "given": "Diya hua (Given)",
        "to_find": "Poochha gaya (To Find/Prove)",
        "solution": "Hal (Solution)",
        "step": "Qadam",
        "formula": "Formula",
        "answer": "Jawab",
        "tip": "Exam Tip",
    },
}

# ------------------------------------------------------------------ practice encouragement

ENCOURAGE_STREAK: Final[LocalizedText] = {  # formatted with {streak}
    Language.ENGLISH: "Well done! {streak} correct in a row! 🔥",
    Language.URDU: "شاباش! {streak} سوال لگاتار درست! 🔥",
    Language.URDU_ENGLISH: "Shabash! {streak} sawaal lagataar sahi! 🔥",
}
ENCOURAGE_CORRECT: Final[LocalizedText] = {
    Language.ENGLISH: "Absolutely right! Great job! ✅",
    Language.URDU: "بالکل درست! بہت اچھے! ✅",
    Language.URDU_ENGLISH: "Bilkul sahi! Bohat acha! ✅",
}
ENCOURAGE_STREAK_BROKEN: Final[LocalizedText] = {
    Language.ENGLISH: "Don't give up! You'll get the next one 🌟",
    Language.URDU: "ہمت مت ہارو! اگلا ضرور درست ہوگا 🌟",
    Language.URDU_ENGLISH: "Himmat mat haro! Agle mein zaroor sahi hoga 🌟",
}
ENCOURAGE_WRONG: Final[LocalizedText] = {
    Language.ENGLISH: "No worries, try again 💪",
    Language.URDU: "کوئی بات نہیں، دوبارہ کوشش کرو 💪",
    Language.URDU_ENGLISH: "Koi baat nahi, dobara koshish karo 💪",
}

# ------------------------------------------------------------------ emails
# Formatted with {name}, {code} and {minutes}.

EMAIL_VERIFY_SUBJECT: Final[LocalizedText] = {
    Language.ENGLISH: "MathMentor AI: your verification code {code}",
    Language.URDU: "MathMentor AI: آپ کا تصدیقی کوڈ {code}",
    Language.URDU_ENGLISH: "MathMentor AI: aap ka verification code {code}",
}
EMAIL_VERIFY_BODY: Final[LocalizedText] = {
    Language.ENGLISH: (
        "Hello {name},\n\nYour MathMentor AI verification code is:\n\n    {code}\n\n"
        "Type it in the app to confirm your email. It is valid for {minutes} minutes.\n"
        "If you did not create an account, you can ignore this email.\n\nMathMentor AI"
    ),
    Language.URDU: (
        "السلام علیکم {name}،\n\nآپ کا MathMentor AI تصدیقی کوڈ یہ ہے:\n\n    {code}\n\n"
        "اپنی ای میل کی تصدیق کے لیے یہ کوڈ ایپ میں لکھیں۔ یہ {minutes} منٹ تک کارآمد ہے۔\n"
        "اگر آپ نے اکاؤنٹ نہیں بنایا تو یہ ای میل نظر انداز کر دیں۔\n\nMathMentor AI"
    ),
    Language.URDU_ENGLISH: (
        "Assalam-o-Alaikum {name},\n\nAap ka MathMentor AI verification code yeh hai:\n\n"
        "    {code}\n\nApni email confirm karne ke liye yeh code app mein likhein. "
        "Yeh {minutes} minute tak chalega.\n"
        "Agar aap ne account nahi banaya to is email ko ignore kar dein.\n\nMathMentor AI"
    ),
}
EMAIL_RESET_SUBJECT: Final[LocalizedText] = {
    Language.ENGLISH: "MathMentor AI: password reset code {code}",
    Language.URDU: "MathMentor AI: پاس ورڈ ری سیٹ کوڈ {code}",
    Language.URDU_ENGLISH: "MathMentor AI: password reset ka code {code}",
}
EMAIL_RESET_BODY: Final[LocalizedText] = {
    Language.ENGLISH: (
        "Hello {name},\n\nYour MathMentor AI password reset code is:\n\n    {code}\n\n"
        "Type it in the app and choose a new password. It is valid for {minutes} minutes.\n"
        "If you did not ask for this, ignore this email; your password stays the same."
        "\n\nMathMentor AI"
    ),
    Language.URDU: (
        "السلام علیکم {name}،\n\nآپ کا MathMentor AI پاس ورڈ ری سیٹ کوڈ یہ ہے:\n\n"
        "    {code}\n\nیہ کوڈ ایپ میں لکھیں اور نیا پاس ورڈ بنائیں۔ "
        "یہ {minutes} منٹ تک کارآمد ہے۔\n"
        "اگر آپ نے یہ نہیں مانگا تو یہ ای میل نظر انداز کر دیں؛ آپ کا پاس ورڈ وہی رہے گا۔"
        "\n\nMathMentor AI"
    ),
    Language.URDU_ENGLISH: (
        "Assalam-o-Alaikum {name},\n\nAap ka MathMentor AI password reset code yeh hai:\n\n"
        "    {code}\n\nYeh code app mein likhein aur naya password banayein. "
        "Yeh {minutes} minute tak chalega.\n"
        "Agar aap ne yeh nahi maanga to email ignore kar dein; password wohi rahega."
        "\n\nMathMentor AI"
    ),
}
