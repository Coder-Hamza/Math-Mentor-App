import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/chapter_guard.dart';
import '../../core/constants.dart';
import '../../core/routes.dart';
import '../../core/theme.dart';
import '../../l10n/app_text.dart';
import '../../models/solver_result.dart';
import '../../models/topic.dart';
import '../../models/unit.dart';
import '../../providers/language_provider.dart';
import '../../providers/units_provider.dart';
import '../../services/api_exception.dart';
import '../../services/solver_service.dart';
import '../../widgets/error_view.dart';
import '../../widgets/formula_card.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_scaffold.dart';
import '../../widgets/icon_badge.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/motion.dart';
import '../../widgets/topic_card.dart';
import '../../widgets/tutor_response_card.dart';

/// Smart Question Solver: the student picks the chapter (one of the 12 units), the question and (optionally)
/// the book's answer; the AI solves it step by step in the textbook pattern.
class SolverScreen extends StatefulWidget {
  const SolverScreen({super.key, this.inTab = false});

  /// Shown as a Home tab (the Home screen paints the background).
  final bool inTab;

  @override
  State<SolverScreen> createState() => _SolverScreenState();
}

class _SolverScreenState extends State<SolverScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _question = TextEditingController();
  final TextEditingController _bookAnswer = TextEditingController();
  final FocusNode _questionFocus = FocusNode();
  final ScrollController _scroll = ScrollController();
  final GlobalKey _resultKey = GlobalKey();

  /// The chapter chosen in the dropdown, and the one the shown result was solved for.
  Unit? _chapter;
  Unit? _solvedUnit;

  bool _solving = false;
  ApiException? _error;
  SolverResult? _result;

  /// The server said the question is not maths / not from the chosen chapter.
  /// Cleared as soon as the question or the chapter changes.
  ApiException? _chapterIssue;

  /// Bumped when the chapter is changed from code, to rebuild the dropdown.
  int _pickerVersion = 0;

  @override
  void initState() {
    super.initState();
    _question.addListener(() {
      if (_chapterIssue != null) {
        setState(() => _chapterIssue = null);
      }
    });
    // Usually already cached by Home; loads the chapter list otherwise.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<UnitsProvider>().loadUnits();
      }
    });
  }

  @override
  void dispose() {
    _question.dispose();
    _bookAnswer.dispose();
    _questionFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _solve() async {
    final Unit? chapter = _chapter;
    // A chapter alert on the question field (forceErrorText) fails validate() too,
    // so a question from another chapter is never sent.
    if (_solving ||
        !(_formKey.currentState?.validate() ?? false) ||
        chapter == null) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _solving = true;
      _error = null;
      _result = null;
    });
    try {
      final SolverResult result = await context.read<SolverService>().solve(
        chapter: chapter.title,
        question: _question.text,
        bookAnswer: _bookAnswer.text,
        language: context.read<LanguageProvider>().language,
      );
      if (mounted) {
        setState(() {
          _result = result;
          _solvedUnit = chapter;
        });
        _scrollToResult();
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          if (e.type == ApiErrorType.questionNotInChapter) {
            _chapterIssue = e;
          } else {
            _error = e;
          }
        });
      }
    } finally {
      if (mounted) {
        setState(() => _solving = false);
      }
    }
  }

  void _scrollToResult() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? target = _resultKey.currentContext;
      if (target != null && target.mounted) {
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Unit? _unitNumbered(int? number) {
    final List<Unit> units =
        context.read<UnitsProvider>().units.data ?? const <Unit>[];
    for (final Unit unit in units) {
      if (unit.unitNumber == number) {
        return unit;
      }
    }
    return null;
  }

  /// Why the question cannot be solved in the chosen chapter (the phone's instant
  /// keyword check first, then the server's AI answer), or null when it can.
  ({String message, Unit? suggestion})? _chapterProblem(AppText t) {
    final Unit? chapter = _chapter;
    if (chapter == null) {
      return null;
    }
    final Unit? local = _unitNumbered(
      ChapterGuard.suggestOtherUnit(_question.text, chapter.unitNumber),
    );
    final ApiException? issue = _chapterIssue;
    final Unit? suggestion = local ?? _unitNumbered(issue?.suggestedUnit);
    if (local == null && issue == null) {
      return null;
    }
    if (local == null && !issue!.isMath) {
      return (message: t.questionNotMath, suggestion: null);
    }
    return (
      message: t.questionWrongChapter(
        suggestion == null
            ? null
            : t.unitWithTitle(suggestion.unitNumber, suggestion.title),
      ),
      suggestion: suggestion,
    );
  }

  void _switchChapter(Unit unit) {
    setState(() {
      _chapter = unit;
      _chapterIssue = null;
      _pickerVersion++;
    });
  }

  /// "Dobara Solve Karo": keep the chapter, clear the rest, start again at the top.
  void _reset() {
    setState(() {
      _result = null;
      _error = null;
      _chapterIssue = null;
      _question.clear();
      _bookAnswer.clear();
    });
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
    _questionFocus.requestFocus();
  }

  /// Opens the AI tutor with this question, in the chapter it was solved for.
  Future<void> _askTutor(SolverResult result) async {
    final Unit? unit = _solvedUnit;
    if (unit == null) {
      return;
    }
    final UnitsProvider units = context.read<UnitsProvider>();
    await units.loadTopics(unit.id);
    if (!mounted) {
      return;
    }
    final List<Topic> topics = units.topicsFor(unit.id).data ?? const <Topic>[];
    if (topics.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppText.of(context).topicsLoadFailed)),
      );
      return;
    }
    await Navigator.of(context).pushNamed(
      Routes.tutor,
      arguments: TutorRouteArgs(
        topic: topics.first,
        unit: unit,
        initialQuestion: result.question.length > ApiConfig.maxQuestionLength
            ? result.question.substring(0, ApiConfig.maxQuestionLength)
            : result.question,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final SolverResult? result = _result;
    final AppText t = AppText.of(context);
    return GlassScaffold(
      background: !widget.inTab,
      title: t.solverTitle,
      body: ListView(
        key: const ValueKey<String>('solver-list'),
        controller: _scroll,
        padding: const EdgeInsets.only(top: 4, bottom: 32),
        children: <Widget>[
          _buildForm(),
          if (_solving)
            GlassCard(
              key: const ValueKey<String>('solver-loading'),
              child: LoadingWidget(message: t.solving),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: ErrorView(error: _error!, compact: true, onRetry: _solve),
            ),
          if (result != null)
            KeyedSubtree(
              key: _resultKey,
              child: SolverResultView(
                result: result,
                onSolveAgain: _reset,
                onAskTutor: () => _askTutor(result),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildForm() {
    final GlassPalette p = context.palette;
    final AppText t = AppText.of(context);
    return GlassCard(
      key: const ValueKey<String>('solver-form'),
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              t.solverIntro,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: p.textSecondary),
            ),
            const SizedBox(height: 14),
            _buildChapterPicker(),
            const SizedBox(height: 12),
            // Rebuilt on every keystroke so the chapter alert appears while typing.
            ListenableBuilder(
              listenable: _question,
              builder: (BuildContext context, _) {
                final ({String message, Unit? suggestion})? problem =
                    _chapterProblem(t);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    TextFormField(
                      key: const ValueKey<String>('solver-question'),
                      controller: _question,
                      focusNode: _questionFocus,
                      enabled: !_solving,
                      minLines: 3,
                      maxLines: 8,
                      maxLength: ApiConfig.maxSolverQuestionLength,
                      forceErrorText: problem?.message,
                      decoration: InputDecoration(
                        labelText: t.yourQuestion,
                        hintText: t.questionHint,
                        alignLabelWithHint: true,
                        errorMaxLines: 4,
                      ),
                      validator: (String? v) =>
                          (v ?? '').trim().isEmpty ? t.questionRequired : null,
                    ),
                    if (problem?.suggestion case final Unit unit)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          key: const ValueKey<String>('switch-chapter'),
                          onPressed: _solving
                              ? null
                              : () => _switchChapter(unit),
                          icon: const Icon(Icons.swap_horiz_rounded),
                          label: Text(
                            t.switchToUnit(
                              t.unitWithTitle(unit.unitNumber, unit.title),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey<String>('solver-book-answer'),
              controller: _bookAnswer,
              enabled: !_solving,
              maxLength: ApiConfig.maxSolverBookAnswerLength,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _solve(),
              decoration: InputDecoration(
                labelText: t.bookAnswerLabel,
                hintText: t.bookAnswerHint,
                prefixIcon: const Icon(Icons.fact_check_outlined),
                counterText: '',
              ),
            ),
            const SizedBox(height: 16),
            GradientButton(
              key: const ValueKey<String>('solve-button'),
              onPressed: _solving ? null : _solve,
              icon: const Icon(Icons.search_rounded),
              // The search icon says it already; no emoji in the label.
              child: Text(_solving ? t.solvingShort : t.solve),
            ),
          ],
        ),
      ),
    );
  }

  /// Dropdown with all syllabus chapters ("Unit 1: Complex Numbers", ...).
  Widget _buildChapterPicker() {
    final Loadable<List<Unit>> units = context.watch<UnitsProvider>().units;
    final List<Unit>? list = units.data;
    final ApiException? error = units.error;
    if (list == null && error != null && !units.isLoading) {
      return ErrorView(
        key: const ValueKey<String>('solver-chapter-error'),
        error: error,
        compact: true,
        onRetry: () => context.read<UnitsProvider>().loadUnits(force: true),
      );
    }
    final List<Unit> chapters = list ?? const <Unit>[];
    final AppText t = AppText.of(context);
    return KeyedSubtree(
      key: ValueKey<int>(_pickerVersion),
      child: _chapterDropdown(chapters, t),
    );
  }

  Widget _chapterDropdown(List<Unit> chapters, AppText t) {
    return DropdownButtonFormField<int>(
      key: const ValueKey<String>('solver-chapter'),
      initialValue: _chapter?.id,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: t.chooseChapter,
        hintText: chapters.isEmpty ? t.loadingChapters : t.selectChapter,
        prefixIcon: const Icon(Icons.menu_book_rounded),
      ),
      items: <DropdownMenuItem<int>>[
        for (final Unit unit in chapters)
          DropdownMenuItem<int>(
            value: unit.id,
            child: Text(
              t.unitWithTitle(unit.unitNumber, unit.title),
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: _solving || chapters.isEmpty
          ? null
          : (int? id) => setState(() {
              _chapter = chapters.firstWhere((Unit u) => u.id == id);
              _chapterIssue = null;
            }),
      validator: (int? id) => id == null ? t.chapterRequired : null,
    );
  }
}

/// The solved question: header, steps, formulas, concepts, answer, tip, the board exam
/// answer sheet write-up, buttons.
class SolverResultView extends StatelessWidget {
  const SolverResultView({
    super.key,
    required this.result,
    required this.onSolveAgain,
    required this.onAskTutor,
  });

  final SolverResult result;
  final VoidCallback onSolveAgain;
  final VoidCallback onAskTutor;

  @override
  Widget build(BuildContext context) {
    final GlassPalette p = context.palette;
    final AppText t = AppText.of(context);
    return Column(
      key: const ValueKey<String>('solver-result'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Header(result: result),
        if (result.warning != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: WarningBox(message: result.warning!),
          ),
        if (result.isStructured) ...<Widget>[
          SectionHeader(t.solutionHeader, icon: Icons.stairs_rounded),
          for (final SolverStep step in result.steps)
            SolverStepCard(
              key: ValueKey<String>('solver-step-${step.stepNumber}'),
              step: step,
              initiallyExpanded: step.stepNumber == 1,
            ),
          if (result.formulasApplied.isNotEmpty) ...<Widget>[
            SectionHeader(t.formulas, icon: Icons.functions_rounded),
            _Chips(
              key: const ValueKey<String>('solver-formulas'),
              items: result.formulasApplied,
              color: p.accent,
              mono: true,
            ),
          ],
          if (result.keyConcepts.isNotEmpty) ...<Widget>[
            SectionHeader(t.keyConcepts, icon: Icons.lightbulb_outline),
            _Chips(
              key: const ValueKey<String>('solver-concepts'),
              items: result.keyConcepts,
              color: p.accent,
            ),
          ],
          _AnswerCard(result: result),
        ] else
          GlassCard(
            key: const ValueKey<String>('solver-plain-solution'),
            child: SelectableText(result.solution),
          ),
        _ProTip(tip: result.proTip),
        if (result.isStructured && result.examAnswer.isNotEmpty)
          ExamAnswerCard(text: result.examAnswer),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: GradientButton(
            key: const ValueKey<String>('solve-again'),
            onPressed: onSolveAgain,
            icon: const Icon(Icons.refresh_rounded),
            child: Text(t.solveAgain),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: OutlinedButton.icon(
            key: const ValueKey<String>('ask-tutor'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
            ),
            onPressed: onAskTutor,
            icon: const Icon(Icons.auto_awesome_rounded),
            label: Text(t.askTutorInstead),
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.result});

  final SolverResult result;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Appear(
      child: GlassCard(
        key: const ValueKey<String>('solver-header'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      gradient: context.palette.accentGradient,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      result.chapter,
                      key: const ValueKey<String>('solver-chapter-badge'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelLarge.weight(
                        FontWeight.w700,
                        color: context.palette.onAccent,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                DifficultyBadge(difficulty: result.difficulty),
              ],
            ),
            if (result.methodUsed.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                AppText.of(context).method(result.methodUsed),
                key: const ValueKey<String>('solver-method'),
                style: text.titleMedium.weight(FontWeight.w600),
              ),
            ],
            const SizedBox(height: 6),
            Text(result.question, style: text.bodyMedium),
          ],
        ),
      ),
    );
  }
}

/// One step (Qadam), expandable: explanation, formula and calculation.
class SolverStepCard extends StatelessWidget {
  const SolverStepCard({
    super.key,
    required this.step,
    this.initiallyExpanded = false,
  });

  final SolverStep step;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final GlassPalette p = context.palette;
    final AppText t = AppText.of(context);
    return Appear(
      child: GlassCard(
        blur: false,
        padding: EdgeInsets.zero,
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          leading: GradientCircle(size: 34, child: Text('${step.stepNumber}')),
          title: Text(
            t.stepLabel(step.stepNumber),
            style: text.titleSmall.weight(FontWeight.w700),
          ),
          subtitle: Text(step.title, style: text.bodySmall),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Divider(color: p.glassBorder, height: 1),
            const SizedBox(height: 10),
            Text(step.explanation, style: text.bodyMedium),
            if (step.formulaUsed != null)
              _MathBox(
                key: const ValueKey<String>('step-formula'),
                label: t.formula,
                value: step.formulaUsed!,
                color: p.accent,
              ),
            if (step.calculation != null)
              _MathBox(
                key: const ValueKey<String>('step-calculation'),
                label: t.calculation,
                value: step.calculation!,
                color: p.secondary,
              ),
          ],
        ),
      ),
    );
  }
}

class _MathBox extends StatelessWidget {
  const _MathBox({
    super.key,
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium
                .weight(FontWeight.w700, color: color),
          ),
          const SizedBox(height: 2),
          SelectableText(
            value,
            textDirection: TextDirection.ltr,
            style: mathTextStyle.copyWith(fontSize: 14, color: color),
          ),
        ],
      ),
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({
    super.key,
    required this.items,
    required this.color,
    this.mono = false,
  });

  final List<String> items;
  final Color color;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: <Widget>[
          for (final String item in items)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: color.withValues(alpha: 0.5)),
              ),
              child: Text(
                item,
                style: (mono ? mathTextStyle : const TextStyle()).copyWith(
                  fontSize: 13,
                  color: context.palette.textPrimary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({required this.result});

  final SolverResult result;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final GlassPalette p = context.palette;
    final bool hasBook = result.bookAnswer != null;
    final bool match = result.answerVerified;
    final AppText t = AppText.of(context);
    return Appear(
      child: GlassCard(
        key: const ValueKey<String>('solver-answer'),
        margin: const EdgeInsets.fromLTRB(16, 18, 16, 6),
        tint: hasBook ? (match ? p.success : p.error) : null,
        borderColor: hasBook ? (match ? p.success : p.error) : null,
        glowColor: hasBook && match ? p.success : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(t.answer, style: text.labelLarge),
            const SizedBox(height: 2),
            SelectableText(
              result.ourAnswer,
              key: const ValueKey<String>('solver-our-answer'),
              textDirection: TextDirection.ltr,
              style: mathTextStyle.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
            if (hasBook) ...<Widget>[
              const SizedBox(height: 10),
              IconLabel(
                icon: match ? Icons.verified_rounded : Icons.cancel_rounded,
                label: match ? t.bookMatch : t.bookNoMatch,
                textKey: const ValueKey<String>('book-match'),
                color: match ? p.success : p.error,
                style: text.titleSmall.weight(FontWeight.w700),
              ),
              if (!match)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    t.bookMismatchNote(result.bookAnswer!),
                    key: const ValueKey<String>('book-mismatch-note'),
                    style: text.bodySmall,
                  ),
                ),
            ],
            const SizedBox(height: 10),
            GlassPill(
              key: const ValueKey<String>('solver-sympy-badge'),
              icon: result.sympyVerified
                  ? Icons.check_circle_rounded
                  : Icons.help_outline_rounded,
              color: result.sympyVerified ? p.success : p.textSecondary,
              label: result.sympyVerified ? t.sympyVerified : t.notVerified,
            ),
          ],
        ),
      ),
    );
  }
}

class _ProTip extends StatelessWidget {
  const _ProTip({required this.tip});

  final String tip;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final Color amber = context.palette.secondary;
    return Appear(
      child: GlassCard(
        key: const ValueKey<String>('solver-pro-tip'),
        tint: amber,
        borderColor: amber.withValues(alpha: 0.7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            IconBadge(
              key: const ValueKey<String>('pro-tip-icon'),
              icon: Icons.tips_and_updates_rounded,
              color: amber,
              size: 38,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    AppText.of(context).examTip,
                    style: text.titleSmall.weight(
                      FontWeight.w700,
                      color: amber,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(tip, style: text.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The complete solution the way it is written on the board exam answer sheet:
/// "Q.", Given, To find, Solution, every working line, "Ans:". Can be copied.
class ExamAnswerCard extends StatelessWidget {
  const ExamAnswerCard({super.key, required this.text});

  final String text;

  /// Lines a student writes as headings on the answer sheet (shown bold).
  static bool isHeading(String line) {
    final String l = line.trimLeft().toLowerCase();
    return <String>[
      'q.',
      'given',
      'to find',
      'to prove',
      'solution',
      'ans',
      'hence',
    ].any(l.startsWith);
  }

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppText.of(context).examAnswerCopied)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final GlassPalette p = context.palette;
    final List<String> lines = text.split('\n');
    final AppText t = AppText.of(context);
    return Appear(
      child: GlassCard(
        key: const ValueKey<String>('solver-exam-answer'),
        margin: const EdgeInsets.fromLTRB(16, 18, 16, 6),
        borderColor: p.success.withValues(alpha: 0.7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                IconBadge(
                  icon: Icons.history_edu_rounded,
                  color: p.success,
                  size: 38,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        t.boardExamAnswer,
                        style: textTheme.titleMedium.weight(
                          FontWeight.w700,
                          color: p.success,
                        ),
                      ),
                      Text(t.boardExamHint, style: textTheme.bodySmall),
                    ],
                  ),
                ),
                IconButton(
                  key: const ValueKey<String>('copy-exam-answer'),
                  tooltip: t.copy,
                  onPressed: () => _copy(context),
                  icon: Icon(Icons.copy_rounded, color: p.success),
                ),
              ],
            ),
            Divider(color: p.glassBorder, height: 20),
            // Ruled "answer sheet": one line of working per row.
            for (final String line in lines)
              line.trim().isEmpty
                  ? const SizedBox(height: 8)
                  : Container(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: p.glassBorder.withValues(alpha: 0.5),
                          ),
                        ),
                      ),
                      // Answer sheets are English: left-to-right even in Urdu.
                      child: SelectableText(
                        line,
                        textDirection: TextDirection.ltr,
                        style: mathTextStyle.copyWith(
                          fontSize: 15,
                          height: 1.4,
                          color: p.textPrimary,
                          fontWeight: isHeading(line)
                              ? FontWeight.w700
                              : FontWeight.w400,
                        ),
                      ),
                    ),
          ],
        ),
      ),
    );
  }
}
