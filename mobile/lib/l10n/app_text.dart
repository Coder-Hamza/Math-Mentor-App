import 'package:flutter/widgets.dart';

import '../models/topic.dart';
import '../services/api_exception.dart';
import 'app_language.dart';

/// Every text the app shows, in English, Urdu and Roman Urdu.
///
/// Each text lists its three versions side by side: `_t(english, urdu, roman)`.
/// Read it with `AppText.of(context)`; it works in build methods and callbacks.
/// Maths (formulas, answers, unit and topic names from the syllabus) is never
/// translated.
class AppText {
  const AppText(this.language);

  final AppLanguage language;

  /// The texts of the nearest [AppTextScope]; Roman Urdu when there is none.
  static AppText of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppTextScope>()?.text ??
      const AppText(AppLanguage.fallback);

  String _t(String en, String ur, String ro) => switch (language) {
    AppLanguage.english => en,
    AppLanguage.urdu => ur,
    AppLanguage.romanUrdu => ro,
  };

  /// Whole minutes, rounded up (never 0).
  static int _minutes(int seconds) => seconds <= 60 ? 1 : (seconds + 59) ~/ 60;

  // ---------------------------------------------------------------- general

  String get tagline => _t(
    'Sindh Board HSC-I Mathematics',
    'سندھ بورڈ ایچ ایس سی-I ریاضی',
    'Sindh Board HSC-I Mathematics',
  );
  String get retry => _t('Try again', 'دوبارہ کوشش کریں', 'Dobara try karein');
  String get cancel => _t('Cancel', 'منسوخ', 'Cancel');
  String get home => _t('Home', 'ہوم', 'Home');
  String get copy => _t('Copy', 'کاپی', 'Copy');
  String get send => _t('Send', 'بھیجیں', 'Send');
  String get loading => _t('Loading', 'لوڈ ہو رہا ہے', 'Loading');
  String get lightMode => _t('Light mode', 'لائٹ موڈ', 'Light mode');
  String get darkMode => _t('Dark mode', 'ڈارک موڈ', 'Dark mode');
  String get languageMenu => _t('Language', 'زبان', 'Zubaan (Language)');
  String unitLabel(int number) =>
      _t('Unit $number', 'یونٹ $number', 'Unit $number');
  String unitWithTitle(int number, String title) =>
      '${unitLabel(number)}: $title';
  String difficulty(Difficulty d) => switch (d) {
    Difficulty.easy => _t('Easy', 'آسان', 'Easy'),
    Difficulty.medium => _t('Medium', 'درمیانہ', 'Medium'),
    Difficulty.hard => _t('Hard', 'مشکل', 'Hard'),
  };
  String percentCorrect(int correct, int attempts) => _t(
    '$correct/$attempts correct',
    '$correct/$attempts درست',
    '$correct/$attempts sahi',
  );

  // ---------------------------------------------------------------- auth

  String get loginSubtitle => _t(
    'Log in and start learning',
    'لاگ اِن کریں اور سیکھنا شروع کریں',
    'Login karein aur seekhna shuru karein',
  );
  String get registerSubtitle =>
      _t('Create a new account', 'نیا اکاؤنٹ بنائیں', 'Naya account banayein');
  String get sessionExpired => _t(
    'Your session has ended. Please log in again.',
    'سیشن ختم ہو گیا۔ دوبارہ لاگ اِن کریں۔',
    'Session khatam ho gaya. Dobara login karein.',
  );
  String get email => _t('Email', 'ای میل', 'Email');
  String get password => _t('Password', 'پاس ورڈ', 'Password');
  String get name => _t('Name', 'نام', 'Naam (Name)');
  String get showPassword =>
      _t('Show password', 'پاس ورڈ دکھائیں', 'Show password');
  String get hidePassword =>
      _t('Hide password', 'پاس ورڈ چھپائیں', 'Hide password');
  String get login => _t('Login', 'لاگ اِن', 'Login');
  String get register => _t('Register', 'رجسٹر', 'Register');
  String get toRegister => _t(
    "Don't have an account? Register",
    'اکاؤنٹ نہیں ہے؟ رجسٹر کریں',
    'Account nahi hai? Register karein',
  );
  String get toLogin => _t(
    'Already have an account? Log in',
    'پہلے سے اکاؤنٹ ہے؟ لاگ اِن کریں',
    'Pehle se account hai? Login karein',
  );

  // validators
  String get emailRequired => _t(
    'Email is required',
    'ای میل ضروری ہے',
    'Email zaroori hai (Email is required)',
  );
  String get emailInvalid => _t(
    'Enter a valid email',
    'درست ای میل لکھیں',
    'Sahi email likhein (Enter a valid email)',
  );
  String get passwordRequired => _t(
    'Password is required',
    'پاس ورڈ ضروری ہے',
    'Password zaroori hai (Password is required)',
  );
  String passwordTooShort(int min) => _t(
    'Password must be at least $min characters',
    'پاس ورڈ کم از کم $min حروف کا ہو',
    'Password kam az kam $min characters ka ho (At least $min characters)',
  );
  String get passwordTooLong => _t(
    'Password is too long (max 128 characters)',
    'پاس ورڈ بہت لمبا ہے (زیادہ سے زیادہ 128 حروف)',
    'Password bohat lamba hai (Max 128 characters)',
  );
  String get nameRequired => _t(
    'Name is required',
    'نام ضروری ہے',
    'Naam zaroori hai (Name is required)',
  );
  String get nameTooLong => _t(
    'Name is too long',
    'نام بہت لمبا ہے',
    'Naam bohat lamba hai (Name is too long)',
  );
  String get nameTooShort => _t(
    'Name must be at least 2 letters',
    'نام کم از کم 2 حروف کا ہو',
    'Naam kam az kam 2 huroof ka ho (At least 2 letters)',
  );
  String get nameInvalid => _t(
    'Use letters only (spaces, dots and hyphens are fine)',
    'صرف حروف لکھیں (اسپیس، نقطہ اور ہائفن ٹھیک ہیں)',
    'Sirf huroof likhein — numbers ya symbols nahi (Letters only)',
  );
  String get emailTooLong => _t(
    'Email is too long',
    'ای میل بہت لمبی ہے',
    'Email bohat lambi hai (Email is too long)',
  );
  String get passwordEdgeSpaces => _t(
    'Password cannot start or end with a space',
    'پاس ورڈ کے شروع یا آخر میں اسپیس نہ ہو',
    'Password ke shuru ya aakhir mein space na ho',
  );
  String get passwordNeedsLetterAndDigit => _t(
    'Use at least one letter and one number',
    'کم از کم ایک حرف اور ایک نمبر لکھیں',
    'Kam az kam 1 letter aur 1 number zaroori hai',
  );
  String get confirmPassword =>
      _t('Confirm password', 'پاس ورڈ دوبارہ لکھیں', 'Password dobara likhein');
  String get confirmPasswordRequired => _t(
    'Please type the password again',
    'پاس ورڈ دوبارہ لکھیں',
    'Password dobara likhein (Confirm password)',
  );
  String get passwordsDoNotMatch => _t(
    'Passwords do not match',
    'دونوں پاس ورڈ ایک جیسے نہیں',
    'Dono password match nahi karte (Passwords do not match)',
  );
  String ruleLength(int min) =>
      _t('$min+ characters', 'کم از کم $min حروف', '$min+ characters');
  String get ruleLetter => _t('A letter', 'ایک حرف', '1 letter');
  String get ruleDigit => _t('A number', 'ایک نمبر', '1 number');

  // email verification
  String get verifyTitle =>
      _t('Verify your email', 'ای میل کی تصدیق کریں', 'Email verify karein');
  String verifySubtitle(String email) => _t(
    'We sent a 6-digit code to $email. Enter it below.',
    'ہم نے $email پر 6 ہندسوں کا کوڈ بھیجا ہے۔ نیچے لکھیں۔',
    'Humne $email par 6-digit code bheja hai. Neeche likhein.',
  );
  String get verifyHint => _t(
    'Not in your inbox? Check the Spam folder.',
    'ان باکس میں نہیں؟ اسپام فولڈر دیکھیں۔',
    'Inbox mein nahi? Spam folder check karein.',
  );
  String get code => _t('6-digit code', '6 ہندسوں کا کوڈ', '6-digit code');
  String get codeRequired =>
      _t('Enter the code', 'کوڈ لکھیں', 'Code likhein (Enter the code)');
  String get codeInvalidFormat => _t(
    'The code has 6 digits',
    'کوڈ 6 ہندسوں کا ہے',
    'Code 6 digits ka hai (6 digits)',
  );
  String get verifyButton =>
      _t('Verify and continue', 'تصدیق کریں', 'Verify karein');
  String get resendCode =>
      _t('Send a new code', 'نیا کوڈ بھیجیں', 'Naya code bhejein');
  String resendIn(int seconds) => _t(
    'New code in $seconds s',
    'نیا کوڈ $seconds سیکنڈ میں',
    'Naya code $seconds second mein',
  );
  String get codeSent => _t(
    'A new code has been sent.',
    'نیا کوڈ بھیج دیا گیا ہے۔',
    'Naya code bhej diya gaya hai.',
  );
  // solver chapter check
  /// [suggestion] is e.g. "Unit 3: Vectors"; null when the chapter is not known.
  String questionWrongChapter(String? suggestion) => suggestion == null
      ? _t(
          'This question does not belong to the chosen chapter. Please pick the right chapter.',
          'یہ سوال منتخب کردہ باب کا نہیں ہے۔ درست باب منتخب کریں۔',
          'Ye sawal chune hue chapter ka nahi hai. Sahi chapter select karein.',
        )
      : _t(
          'This question is from $suggestion, not the chosen chapter. Change the chapter above.',
          'یہ سوال $suggestion کا ہے، منتخب کردہ باب کا نہیں۔ اوپر باب بدلیں۔',
          'Ye sawal $suggestion ka hai, chune hue chapter ka nahi. Upar chapter badlein.',
        );
  String get questionNotMath => _t(
    'This is not an HSC-I maths question. Please type a question from your book.',
    'یہ ایچ ایس سی-I ریاضی کا سوال نہیں ہے۔ اپنی کتاب کا سوال لکھیں۔',
    'Ye HSC-I maths ka sawal nahi hai. Apni book ka sawal likhein.',
  );
  String switchToUnit(String unit) =>
      _t('Switch to $unit', '$unit منتخب کریں', '$unit select karein');

  // forgot password
  String get forgotPasswordLink =>
      _t('Forgot password?', 'پاس ورڈ بھول گئے؟', 'Password bhool gaye?');
  String get forgotTitle =>
      _t('Reset your password', 'نیا پاس ورڈ بنائیں', 'Naya password banayein');
  String get forgotSubtitle => _t(
    'Enter the email of your account. We will send you a 6-digit code.',
    'اپنے اکاؤنٹ کی ای میل لکھیں۔ ہم آپ کو 6 ہندسوں کا کوڈ بھیجیں گے۔',
    'Apne account ki email likhein. Hum 6-digit code bhejenge.',
  );
  String get sendCode => _t('Send code', 'کوڈ بھیجیں', 'Code bhejein');
  String resetSubtitle(String email) => _t(
    'If $email has an account, a code is on its way. Enter it with your new password.',
    'اگر $email کا اکاؤنٹ ہے تو کوڈ بھیج دیا گیا ہے۔ کوڈ اور نیا پاس ورڈ لکھیں۔',
    'Agar $email ka account hai to code bhej diya gaya hai. Code aur naya password likhein.',
  );
  String get newPassword => _t('New password', 'نیا پاس ورڈ', 'Naya password');
  String get savePassword => _t(
    'Save and log in',
    'محفوظ کریں اور لاگ اِن کریں',
    'Save karein aur login karein',
  );
  String get changeEmail => _t('Change email', 'ای میل بدلیں', 'Email badlein');
  String get useAnotherEmail => _t(
    'Use another email',
    'دوسری ای میل استعمال کریں',
    'Doosri email use karein',
  );

  // ---------------------------------------------------------------- errors

  String apiError(ApiException e) => switch (e.type) {
    ApiErrorType.noInternet => _t(
      'Please check your internet connection.',
      'انٹرنیٹ کنکشن چیک کریں۔',
      'Internet connection check karein.',
    ),
    ApiErrorType.serverDown => _t(
      'Could not reach the server. Please try again later.',
      'سرور سے رابطہ نہیں ہوا۔ تھوڑی دیر بعد کوشش کریں۔',
      'Server se connection nahi hua. Thodi der baad try karein.',
    ),
    ApiErrorType.timeout => _t(
      'The request timed out, please try again.',
      'درخواست کا وقت ختم ہو گیا، دوبارہ کوشش کریں۔',
      'Request timeout, dobara try karein.',
    ),
    ApiErrorType.unauthorized => sessionExpired,
    ApiErrorType.invalidCredentials => _t(
      'Incorrect email or password.',
      'ای میل یا پاس ورڈ غلط ہے۔',
      'Email ya password ghalat hai. (Incorrect email or password)',
    ),
    ApiErrorType.emailTaken => _t(
      'An account with this email already exists.',
      'اس ای میل سے اکاؤنٹ پہلے سے بنا ہوا ہے۔',
      'Is email se account pehle se bana hua hai. (Email already registered)',
    ),
    ApiErrorType.tooManyAttempts => _t(
      'Too many wrong passwords. Try again in 15 minutes.',
      'بہت زیادہ غلط پاس ورڈ۔ 15 منٹ بعد دوبارہ کوشش کریں۔',
      'Bohat zyada ghalat password. 15 minute baad dobara try karein. '
          '(Too many wrong passwords)',
    ),
    ApiErrorType.emailNotVerified => _t(
      'Please verify your email first. We sent you a code.',
      'پہلے اپنی ای میل کی تصدیق کریں۔ ہم نے آپ کو کوڈ بھیجا ہے۔',
      'Pehle email verify karein. Humne code bhej diya hai.',
    ),
    ApiErrorType.invalidCode => _t(
      'Wrong or expired code. Check it, or ask for a new one.',
      'کوڈ غلط ہے یا اس کی مدت ختم ہو گئی۔ دوبارہ دیکھیں یا نیا کوڈ منگوائیں۔',
      'Code ghalat hai ya expire ho gaya. Check karein ya naya code mangwayein.',
    ),
    ApiErrorType.tooManyCodes =>
      e.retryAfterSeconds == null
          ? _t(
              'Too many codes requested. Please wait a little.',
              'بہت زیادہ کوڈ مانگے گئے۔ تھوڑا انتظار کریں۔',
              'Bohat zyada codes mangwaye. Thora intezar karein.',
            )
          : _t(
              'Please wait ${_minutes(e.retryAfterSeconds!)} min before asking for a new code.',
              'نیا کوڈ مانگنے سے پہلے ${_minutes(e.retryAfterSeconds!)} منٹ انتظار کریں۔',
              'Naya code ${_minutes(e.retryAfterSeconds!)} minute baad mangwayein.',
            ),
    ApiErrorType.emailUnavailable => _t(
      'The email could not be sent. Please try again in a few minutes.',
      'ای میل نہیں بھیجی جا سکی۔ چند منٹ بعد دوبارہ کوشش کریں۔',
      'Email nahi bheji ja saki. Kuch minute baad dobara try karein.',
    ),
    ApiErrorType.questionNotInChapter =>
      e.isMath ? questionWrongChapter(null) : questionNotMath,
    ApiErrorType.aiUnavailable => _t(
      'The AI tutor is not available right now, please try again later.',
      'اے آئی ٹیوٹر ابھی دستیاب نہیں، تھوڑی دیر بعد کوشش کریں۔',
      'AI tutor abhi available nahi, thodi der baad try karein.',
    ),
    ApiErrorType.aiBusy => _t(
      'The AI tutor is very busy. Try again in a minute.',
      'اے آئی ٹیوٹر ابھی بہت مصروف ہے۔ ایک منٹ بعد دوبارہ کوشش کریں۔',
      'AI tutor abhi bohat busy hai. Ek minute baad dobara try karein.',
    ),
    ApiErrorType.notFound => _t(
      'Not found.',
      'یہ چیز نہیں ملی۔',
      'Yeh cheez nahi mili. (Not found)',
    ),
    ApiErrorType.validation => _t(
      'Invalid input. ${e.serverMessage ?? 'Please check your input.'}',
      'معلومات درست نہیں۔ ${e.serverMessage ?? ''}'.trim(),
      'Maloomat theek nahi. ${e.serverMessage ?? 'Please check your input.'}',
    ),
    ApiErrorType.server => _t(
      'Something went wrong on the server. Please try again.',
      'سرور میں مسئلہ آ گیا۔ دوبارہ کوشش کریں۔',
      'Server mein masla aa gaya. Dobara try karein.',
    ),
    ApiErrorType.unknown => _t(
      'Something went wrong. Please try again.',
      'کچھ غلط ہو گیا۔ دوبارہ کوشش کریں۔',
      'Kuch ghalat ho gaya. Dobara try karein.',
    ),
  };

  // ---------------------------------------------------------------- home

  String get tabUnits => _t('Units', 'یونٹس', 'Units');
  String get tabSolver => _t('Solver', 'حل', 'Solver');
  String get tabPractice => _t('Practice', 'مشق', 'Practice');
  String get tabProgress => _t('Progress', 'پیش رفت', 'Progress');
  String get tabSettings => _t('Settings', 'ترتیبات', 'Settings');
  String get logout => _t('Logout', 'لاگ آؤٹ', 'Logout');
  String get logoutTitle => _t('Log out?', 'لاگ آؤٹ کریں؟', 'Logout karein?');
  String get logoutBody => _t(
    'You will need to log in again.',
    'آپ کو دوبارہ لاگ اِن کرنا ہوگا۔',
    'Aap ko dobara login karna hoga.',
  );
  String get loadingUnits => _t(
    'Loading units...',
    'یونٹس لوڈ ہو رہے ہیں...',
    'Units load ho rahe hain...',
  );
  String greeting(String? name) => name == null
      ? _t('Hello!', 'السلام علیکم!', 'Assalam-o-Alaikum!')
      : _t(
          'Hello, $name!',
          'السلام علیکم، $name!',
          'Assalam-o-Alaikum, $name!',
        );
  String get whichUnit => _t(
    'Which unit shall we study today? ($tagline)',
    'آج کون سا یونٹ پڑھیں گے؟ ($tagline)',
    'Aaj kaunsa unit parhenge? ($tagline)',
  );

  // ---------------------------------------------------------------- unit / topic

  String get loadingTopics => _t(
    'Loading topics...',
    'ٹاپکس لوڈ ہو رہے ہیں...',
    'Topics load ho rahe hain...',
  );
  String textbookPage(int page) =>
      _t('Textbook page $page', 'کتاب صفحہ $page', 'Textbook page $page');
  String page(int page) => _t('Page $page', 'صفحہ $page', 'Page $page');
  String get askAiTutor =>
      _t('Ask AI Tutor', 'اے آئی ٹیوٹر سے پوچھیں', 'Ask AI Tutor');
  String get formulas => _t('Formulas', 'فارمولے', 'Formulas');
  String get recentQuestions =>
      _t('Recent questions', 'حالیہ سوالات', 'Recent questions');
  String get noFormulas => _t(
    'No formulas for this topic yet.',
    'اس ٹاپک کے لیے ابھی فارمولے نہیں ہیں۔',
    'Is topic ke liye formulas abhi nahi hain.',
  );

  // ---------------------------------------------------------------- tutor

  String get aiTutor => _t('AI Tutor', 'اے آئی ٹیوٹر', 'AI Tutor');
  String get askHint => _t(
    'Type your question...',
    'اپنا سوال لکھیں...',
    'Apna sawal likhein...',
  );
  String get unsentTitle =>
      _t('Question not sent', 'سوال نہیں بھیجا گیا', 'Sawaal bheja nahi gaya');
  String get unsentBody => _t(
    'Your question has not been sent yet. Going back will delete it.',
    'آپ کا لکھا ہوا سوال ابھی نہیں بھیجا گیا۔ واپس جانے سے یہ مٹ جائے گا۔',
    'Aap ka likha hua sawaal abhi send nahi hua. Wapas jaane se yeh mit jayega.',
  );
  String get stayHere => _t('Stay here', 'یہیں رہیں', 'Yahin rahein');
  String get discard => _t('Discard', 'چھوڑ دیں', 'Chhor dein');
  String suggestExplain(String topic) => _t(
    'Explain $topic with an example',
    '$topic کو مثال کے ساتھ سمجھائیں',
    '$topic ko example ke saath samjhayein',
  );
  String suggestExam(String topic) => _t(
    'Solve a board-exam style question on $topic',
    '$topic کا ایک بورڈ امتحان جیسا سوال حل کریں',
    '$topic ka aik board exam jaisa sawal hal karein',
  );
  String get tutorEmpty => _t(
    'Ask anything about this topic.\nYou will get a step-by-step answer.',
    'اس ٹاپک کے بارے میں کوئی بھی سوال پوچھیں۔\nجواب مرحلہ وار ملے گا۔',
    'Is topic ke bare mein koi bhi sawal poochein.\nJawab step-by-step milega.',
  );
  String get tutorThinking => _t(
    'MathMentor is thinking... (this can take 10–20 seconds)',
    'MathMentor سوچ رہا ہے... (10–20 سیکنڈ لگ سکتے ہیں)',
    'MathMentor soch raha hai... (10–20 seconds lag sakte hain)',
  );
  String get steps => _t('Steps', 'مراحل', 'Steps');
  String get formulasUsed =>
      _t('Formulas used', 'استعمال شدہ فارمولے', 'Formulas used');
  String get sympyVerified =>
      _t('SymPy verified', 'SymPy سے تصدیق شدہ', 'SymPy verified');
  String get possibleMistake =>
      _t('Possible mistake found', 'ممکنہ غلطی ملی', 'Possible mistake found');
  String get notVerified =>
      _t('Not verified', 'تصدیق نہیں ہوئی', 'Not verified');

  // ---------------------------------------------------------------- practice

  String get practice => tabPractice;
  String practiceUnit(int number) => '$practice: ${unitLabel(number)}';
  String get loadingQuestions => _t(
    'Loading questions...',
    'سوالات لوڈ ہو رہے ہیں...',
    'Sawaal load ho rahe hain...',
  );
  String get answerHint => _t(
    'Type your answer (e.g. 3/2, 2 + 3i, x = 1, y = 2)',
    'اپنا جواب لکھیں (مثلاً 3/2، 2 + 3i، x = 1, y = 2)',
    'Apna jawab likhein (e.g. 3/2, 2 + 3i, x = 1, y = 2)',
  );
  String get checking =>
      _t('Checking...', 'چیک ہو رہا ہے...', 'Check ho raha hai...');
  String get submit => _t('Submit', 'جمع کریں', 'Submit');
  String get seeResult => _t('See result', 'نتیجہ دیکھیں', 'Result dekhein');
  String get nextQuestion => _t('Next question', 'اگلا سوال', 'Agla Sawaal');
  String questionCounter(int number, int total) => _t(
    'Question $number/$total',
    'سوال $number/$total',
    'Sawaal $number/$total',
  );
  String get sessionComplete =>
      _t('Session complete!', 'سیشن مکمل!', 'Session mukammal!');
  String get pointsEarned =>
      _t('Points earned', 'حاصل کردہ پوائنٹس', 'Points earned');
  String get correctCount => _t('Correct', 'درست', 'Sahi (correct)');
  String get wrongCount => _t('Wrong', 'غلط', 'Ghalat (wrong)');
  String get playAgain => _t('Play again', 'دوبارہ کھیلو', 'Dobara Khelo');
  String get noPracticeQuestions => _t(
    'No practice questions yet.',
    'ابھی مشق کے لیے کوئی سوال نہیں۔',
    'Abhi practice ke liye koi sawaal nahi.',
  );
  String get rightAnswer => _t('Correct answer!', 'درست جواب!', 'Sahi jawab!');
  String get wrongAnswer => _t('Wrong answer', 'غلط جواب', 'Ghalat jawab');
  String get correctAnswerLabel =>
      _t('Correct answer', 'درست جواب', 'Sahi jawab');
  String get explanation => _t('Explanation', 'وضاحت', 'Explanation');
  String streak(int n) => _t('🔥 Streak: $n', '🔥 لگاتار: $n', '🔥 Streak: $n');
  String get alreadySolved => _t(
    'You already solved this question, so no points this time.',
    'یہ سوال پہلے ہی حل ہو چکا ہے، اس دفعہ پوائنٹس نہیں۔',
    'Yeh sawaal pehle hi solve ho chuka hai, is dafa points nahi.',
  );
  String pointsPill(int points) =>
      _t('+$points pts', '+$points پوائنٹس', '+$points pts');

  // ---------------------------------------------------------------- progress

  String get myProgress => _t('My Progress', 'میری پیش رفت', 'Meri Progress');
  String get loadingProgress => _t(
    'Loading progress...',
    'پیش رفت لوڈ ہو رہی ہے...',
    'Progress load ho rahi hai...',
  );
  String get unitProgress =>
      _t('Unit progress', 'یونٹ کی پیش رفت', 'Unit progress');
  String get weakTopics => _t('Weak topics', 'کمزور ٹاپکس', 'Weak topics');
  String get weakTopicsHint => _t(
    'Start practising, and your weak topics will show up here.',
    'مشق شروع کریں، پھر یہاں آپ کے کمزور ٹاپکس نظر آئیں گے۔',
    'Practice shuru karein, phir yahan aap ke kamzor topics nazar aayenge.',
  );
  String get noWeakTopics => _t(
    'Great! No weak topics! 🌟',
    'بہت اچھے! کوئی کمزور ٹاپک نہیں! 🌟',
    'Bohat acha! Koi kamzor topic nahi hai! 🌟',
  );
  String get noProgress => _t(
    "You haven't solved any questions yet, start practising! 📚",
    'ابھی کوئی سوال حل نہیں کیا، مشق شروع کریں! 📚',
    'Abhi koi sawaal hall nahi kiya, practice shuru karein! 📚',
  );
  String get startPractice =>
      _t('Start practising', 'مشق شروع کریں', 'Practice shuru karein');
  String get practiseNow => _t('Practise', 'مشق کریں', 'Practice karein');
  String get statPoints => _t('Points', 'پوائنٹس', 'Points');
  String get statAccuracy => _t('Accuracy', 'درستگی', 'Accuracy');
  String get statStreak => _t('Streak', 'لگاتار', 'Streak');
  String get statAttempted => _t('Attempted', 'کوشش کی', 'Attempted');
  String topicsPractised(int done, int total) => _t(
    '$done/$total topics practised',
    '$done/$total ٹاپکس کی مشق ہوئی',
    '$done/$total topics practised',
  );

  // ---------------------------------------------------------------- solver

  String get solverTitle =>
      _t('Solve a Question', 'سوال حل کرو', 'Sawal Hal Karo');
  String get solverIntro => _t(
    "Write the question you didn't understand here. We will solve it and "
        'explain every step.',
    'جو سوال سمجھ نہیں آیا، یہاں لکھیں۔ ہم ہر قدم سمجھا کر حل کریں گے۔',
    'Jo sawal samajh nahi aaya, yahan likhein. Hum har qadam '
        'samjha kar hal karenge.',
  );
  String get solving => _t(
    'Solving... every step is being written.\n(this can take 20-40 seconds)',
    'سوال حل ہو رہا ہے... ہر قدم لکھا جا رہا ہے۔\n(20-40 سیکنڈ لگ سکتے ہیں)',
    'Sawal hal ho raha hai... har qadam likha ja raha hai.\n'
        '(20-40 seconds lag sakte hain)',
  );
  String get yourQuestion => _t('Your question', 'اپنا سوال', 'Apna sawal');
  String get questionHint => _t(
    'Write your question here...',
    'اپنا سوال یہاں لکھیں...',
    'Apna sawal yahan likhein...',
  );
  String get questionRequired => _t(
    'Please write the question',
    'سوال لکھنا ضروری ہے',
    'Sawal likhna zaroori hai',
  );
  String get bookAnswerLabel => _t(
    "Book's answer (optional)",
    'کتاب کا جواب (اختیاری)',
    'Book ka jawab (optional)',
  );
  String get bookAnswerHint => _t(
    'If the book gives the answer, write it here',
    'اگر کتاب میں جواب دیا ہے تو لکھیں',
    'Agar book mein jawab diya hai to likhein',
  );
  String get solvingShort =>
      _t('Solving...', 'حل ہو رہا ہے...', 'Hal ho raha hai...');
  String get solve => _t('Solve', 'حل کرو', 'Hal Karo');
  String get chooseChapter =>
      _t('Choose chapter', 'باب چنیں', 'Chapter chunein');
  String get loadingChapters => _t(
    'Loading chapters...',
    'ابواب لوڈ ہو رہے ہیں...',
    'Chapters load ho rahe hain...',
  );
  String get selectChapter => _t(
    'Select your chapter',
    'اپنا باب منتخب کریں',
    'Apna chapter select karein',
  );
  String get chapterRequired => _t(
    'Please choose a chapter',
    'باب چننا ضروری ہے',
    'Chapter chunna zaroori hai',
  );
  String get topicsLoadFailed => _t(
    "This unit's topics could not be loaded. Please try again.",
    'اس یونٹ کے ٹاپکس لوڈ نہیں ہو سکے۔ دوبارہ کوشش کریں۔',
    'Is unit ke topics load nahi ho sake. Dobara try karein.',
  );

  /// "Pehla Qadam", "پہلا قدم", "Step 1".
  String stepLabel(int number) {
    const List<String> roman = <String>[
      'Pehla', 'Doosra', 'Teesra', 'Chautha', 'Paanchwan', //
      'Chhata', 'Saatwan', 'Aathwan', 'Nawan', 'Daswan',
    ];
    const List<String> urdu = <String>[
      'پہلا', 'دوسرا', 'تیسرا', 'چوتھا', 'پانچواں', //
      'چھٹا', 'ساتواں', 'آٹھواں', 'نواں', 'دسواں',
    ];
    final bool named = number >= 1 && number <= roman.length;
    return _t(
      'Step $number',
      named ? '${urdu[number - 1]} قدم' : 'قدم $number',
      named ? '${roman[number - 1]} Qadam' : 'Qadam $number',
    );
  }

  String get solutionHeader => _t('Solution', 'حل', 'Hal (Solution)');
  String get keyConcepts => _t('Key Concepts', 'اہم تصورات', 'Key Concepts');
  String get solveAgain =>
      _t('Solve another', 'دوبارہ حل کرو', 'Dobara Solve Karo');
  String get askTutorInstead =>
      _t('Ask the AI Tutor', 'اے آئی ٹیوٹر سے پوچھیں', 'AI Tutor se poochein');
  String method(String method) =>
      _t('Method: $method', 'طریقہ: $method', 'Tareeqa: $method');
  String get formula => _t('Formula', 'فارمولا', 'Formula');
  String get calculation => _t('Calculation', 'حساب', 'Calculation');
  String get answer => _t('Answer', 'جواب', 'Jawab');
  String get bookMatch => _t(
    "✅ Matches the book's answer!",
    '✅ کتاب کے جواب سے ملتا ہے!',
    '✅ Book ke jawab se match karta hai!',
  );
  String get bookNoMatch => _t(
    "❌ Does not match the book's answer",
    '❌ کتاب کے جواب سے نہیں ملتا',
    '❌ Book ke jawab se match nahi',
  );
  String bookMismatchNote(String bookAnswer) => _t(
    "Book's answer: $bookAnswer\n"
        'Books sometimes have printing mistakes — please confirm with your '
        'teacher.',
    'کتاب کا جواب: $bookAnswer\n'
        'کتاب میں کبھی کبھی چھپائی کی غلطی ہوتی ہے — اپنے استاد سے تصدیق کریں۔',
    'Book ka jawab: $bookAnswer\n'
        'Book mein kabhi kabhi print ki ghalti hoti hai — apne '
        'teacher se confirm karein.',
  );
  String get examTip => _t('Exam Tip', 'امتحانی ٹپ', 'Exam Tip');
  String get boardExamAnswer =>
      _t('Board Exam Answer', 'بورڈ امتحان کا جواب', 'Board Exam Answer');
  String get boardExamHint => _t(
    'Write it exactly like this in the paper — full marks',
    'پرچے میں بالکل ایسے لکھیں — پورے نمبر',
    'Paper mein bilkul aise likhein — poore marks',
  );
  String get examAnswerCopied => _t(
    'Board exam answer copied',
    'بورڈ امتحان کا جواب کاپی ہو گیا',
    'Board exam answer copy ho gaya',
  );

  // ---------------------------------------------------------------- settings

  String get settings => tabSettings;
  String get account => _t('Account', 'اکاؤنٹ', 'Account');
  String get appearance => _t('Appearance', 'ظاہری شکل', 'Theme');
  String get darkModeHint => _t(
    'Easier on the eyes at night',
    'رات کو آنکھوں کے لیے آرام دہ',
    'Raat ko aankhon ke liye aasaan',
  );
  String get languageSection => _t('Language', 'زبان', 'Zubaan (Language)');
  String get languageHint => _t(
    'For the whole app and the AI answers',
    'پوری ایپ اور اے آئی کے جوابات کے لیے',
    'Poori app aur AI ke jawab ke liye',
  );
  String get dataSection => _t('Data', 'ڈیٹا', 'Data');
  String get clearHistory => _t(
    'Clear recent questions',
    'حالیہ سوالات مٹائیں',
    'Recent questions mitayein',
  );
  String get clearHistoryHint => _t(
    'Removes the questions saved on this phone',
    'اس فون میں محفوظ سوالات ہٹا دیتا ہے',
    'Is phone mein save sawaal hata deta hai',
  );
  String get clearHistoryTitle => _t(
    'Clear recent questions?',
    'حالیہ سوالات مٹائیں؟',
    'Recent questions mitayein?',
  );
  String get clearHistoryBody => _t(
    'Your progress and points are not affected.',
    'آپ کی پیش رفت اور پوائنٹس پر کوئی اثر نہیں پڑے گا۔',
    'Aap ki progress aur points par koi asar nahi hoga.',
  );
  String get clear => _t('Clear', 'مٹائیں', 'Mitayein');
  String get historyCleared => _t(
    'Recent questions cleared',
    'حالیہ سوالات مٹا دیے گئے',
    'Recent questions mita diye gaye',
  );
  String get about => _t('About', 'ایپ کے بارے میں', 'App ke baare mein');
  String version(String v) => _t('Version $v', 'ورژن $v', 'Version $v');
  String get aboutNote => _t(
    'Answers are written by AI and checked by the SymPy math engine. '
        'If something looks wrong, ask your teacher.',
    'جوابات اے آئی لکھتا ہے اور SymPy میتھ انجن چیک کرتا ہے۔ '
        'کچھ غلط لگے تو اپنے استاد سے پوچھیں۔',
    'Jawab AI likhta hai aur SymPy math engine check karta hai. '
        'Kuch ghalat lage to apne teacher se poochein.',
  );
}

/// Makes the current [AppText] available below it (placed above the Navigator,
/// so every route and dialog sees it).
class AppTextScope extends InheritedWidget {
  const AppTextScope({super.key, required this.text, required super.child});

  final AppText text;

  @override
  bool updateShouldNotify(AppTextScope oldWidget) =>
      text.language != oldWidget.text.language;
}
