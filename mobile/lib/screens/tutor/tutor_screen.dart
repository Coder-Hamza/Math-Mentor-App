import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../l10n/app_language.dart';
import '../../l10n/app_text.dart';
import '../../models/topic.dart';
import '../../models/tutor_response.dart';
import '../../models/unit.dart';
import '../../providers/language_provider.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import '../../core/theme.dart';
import '../../widgets/error_view.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_scaffold.dart';
import '../../widgets/icon_badge.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/tutor_response_card.dart';

/// One question and its answer (or error) in the conversation.
class TutorExchange {
  TutorExchange(this.question);

  final String question;
  TutorResponse? response;
  ApiException? error;
  bool loading = true;
}

/// Chat with the AI tutor about one topic.
class TutorScreen extends StatefulWidget {
  const TutorScreen({
    super.key,
    required this.topic,
    required this.unit,
    this.initialQuestion,
  });

  final Topic topic;
  final Unit unit;

  /// Pre-fills the input (e.g. from "Recent questions"); never sent automatically,
  /// so free-tier AI quota is only used when the student taps Send.
  final String? initialQuestion;

  @override
  State<TutorScreen> createState() => _TutorScreenState();
}

class _TutorScreenState extends State<TutorScreen> with WidgetsBindingObserver {
  late final TextEditingController _input = TextEditingController(
    text: widget.initialQuestion,
  );
  final ScrollController _scroll = ScrollController();
  final List<TutorExchange> _exchanges = <TutorExchange>[];
  bool _keyboardOpen = false;

  bool get _busy => _exchanges.any((TutorExchange e) => e.loading);

  /// A typed question that was never sent — leaving would lose it. A question that
  /// was only pre-filled from "Recent questions" is already saved, so it doesn't count.
  bool get _hasUnsentQuestion {
    final String text = _input.text.trim();
    return text.isNotEmpty && text != (widget.initialQuestion ?? '').trim();
  }

  @override
  void initState() {
    super.initState();
    _input.addListener(() => setState(() {}));
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// When the keyboard opens the list gets shorter; keep the latest answer visible.
  @override
  void didChangeMetrics() {
    if (!mounted) {
      return;
    }
    final bool open = View.of(context).viewInsets.bottom > 0;
    if (open && !_keyboardOpen) {
      _scrollToEnd();
    }
    _keyboardOpen = open;
  }

  Future<void> _confirmLeave() async {
    final AppText t = AppText.of(context);
    final bool? leave = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(t.unsentTitle),
        content: Text(t.unsentBody),
        actions: <Widget>[
          TextButton(
            key: const ValueKey<String>('stay-button'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(t.stayHere),
          ),
          FilledButton(
            key: const ValueKey<String>('discard-button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(t.discard),
          ),
        ],
      ),
    );
    if ((leave ?? false) && mounted) {
      _input.clear();
      Navigator.of(context).pop();
    }
  }

  Future<void> _send() async {
    final String question = _input.text.trim();
    if (question.isEmpty || _busy) {
      return;
    }
    final TutorExchange exchange = TutorExchange(question);
    setState(() {
      _exchanges.add(exchange);
      _input.clear();
    });
    FocusScope.of(context).unfocus();
    await context.read<StorageService>().addRecentQuestion(
      widget.topic.id,
      question,
    );
    await _ask(exchange);
  }

  Future<void> _ask(TutorExchange exchange) async {
    final ApiService api = context.read<ApiService>();
    // The app language at the time of asking (also used for retries).
    final AppLanguage language = context.read<LanguageProvider>().language;
    setState(() {
      exchange
        ..loading = true
        ..error = null;
    });
    _scrollToEnd();
    try {
      exchange.response = await api.askTutor(
        topicId: widget.topic.id,
        question: exchange.question,
        language: language,
      );
    } on ApiException catch (e) {
      exchange.error = e;
    }
    if (!mounted) {
      return;
    }
    setState(() => exchange.loading = false);
    _scrollToEnd();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return PopScope<Object?>(
      canPop: !_hasUnsentQuestion,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) {
          _confirmLeave();
        }
      },
      child: _buildScaffold(text),
    );
  }

  Widget _buildScaffold(TextTheme text) {
    final AppText t = AppText.of(context);
    return GlassScaffold(
      titleWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          GradientText(
            t.aiTutor,
            style: text.titleLarge.weight(FontWeight.w700),
          ),
          Text(
            widget.topic.title,
            overflow: TextOverflow.ellipsis,
            style: text.bodySmall,
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          _ContextBanner(topic: widget.topic, unit: widget.unit),
          Expanded(
            child: _exchanges.isEmpty
                ? _EmptyState(
                    topic: widget.topic,
                    onSuggestion: (String s) => _input.text = s,
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: _exchanges.length,
                    itemBuilder: (_, int i) => _ExchangeView(
                      exchange: _exchanges[i],
                      onRetry: () => _ask(_exchanges[i]),
                    ),
                  ),
          ),
          _InputBar(controller: _input, busy: _busy, onSend: _send),
        ],
      ),
    );
  }
}

class _ContextBanner extends StatelessWidget {
  const _ContextBanner({required this.topic, required this.unit});

  final Topic topic;
  final Unit unit;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      key: const ValueKey<String>('tutor-context'),
      blur: false,
      borderRadius: 14,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Text(
        '${AppText.of(context).unitWithTitle(unit.unitNumber, unit.title)} › '
        '${topic.title} · '
        '${context.watch<LanguageProvider>().language.nativeName}',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.topic, required this.onSuggestion});

  final Topic topic;
  final ValueChanged<String> onSuggestion;

  @override
  Widget build(BuildContext context) {
    final AppText t = AppText.of(context);
    final List<String> suggestions = <String>[
      t.suggestExplain(topic.title),
      t.suggestExam(topic.title),
    ];
    return ListView(
      padding: const EdgeInsets.all(24),
      children: <Widget>[
        const Center(
          child: IconBadge(
            icon: Icons.auto_awesome_rounded,
            size: 76,
            filled: true,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          t.tutorEmpty,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final String s in suggestions)
              ActionChip(label: Text(s), onPressed: () => onSuggestion(s)),
          ],
        ),
      ],
    );
  }
}

class _ExchangeView extends StatelessWidget {
  const _ExchangeView({required this.exchange, required this.onRetry});

  final TutorExchange exchange;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final Widget answer;
    if (exchange.loading) {
      answer = GlassCard(
        margin: const EdgeInsetsDirectional.fromSTEB(16, 6, 40, 6),
        padding: EdgeInsets.zero,
        child: LoadingWidget(
          key: const ValueKey<String>('tutor-loading'),
          message: AppText.of(context).tutorThinking,
        ),
      );
    } else if (exchange.error != null) {
      answer = Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 40, 6),
        child: ErrorView(
          error: exchange.error!,
          compact: true,
          onRetry: onRetry,
        ),
      );
    } else {
      answer = TutorResponseCard(response: exchange.response!);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _QuestionBubble(text: exchange.question),
        answer,
      ],
    );
  }
}

class _QuestionBubble extends StatelessWidget {
  const _QuestionBubble({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.fromLTRB(56, 8, 16, 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          gradient: context.palette.accentGradient,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(16),
            bottomRight: Radius.circular(4),
          ),
        ),
        child: Text(text, style: TextStyle(color: context.palette.onAccent)),
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.busy,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool busy;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final bool canSend = !busy && controller.text.trim().isNotEmpty;
    final GlassPalette p = context.palette;
    return GlassBottomBar(
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: const ValueKey<String>('tutor-input'),
                  controller: controller,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: ApiConfig.maxQuestionLength,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => onSend(),
                  decoration: InputDecoration(
                    hintText: AppText.of(context).askHint,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: TapScale(
                  enabled: canSend,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: canSend ? p.accentGradient : null,
                      color: canSend ? null : p.glass,
                      border: Border.all(color: p.glassBorder),
                      boxShadow: canSend
                          ? <BoxShadow>[
                              BoxShadow(
                                color: p.accent.withValues(alpha: 0.45),
                                blurRadius: 14,
                              ),
                            ]
                          : const <BoxShadow>[],
                    ),
                    child: IconButton(
                      key: const ValueKey<String>('send-button'),
                      tooltip: AppText.of(context).send,
                      color: p.onAccent,
                      disabledColor: p.textSecondary,
                      onPressed: canSend ? onSend : null,
                      icon: const Icon(Icons.send_rounded),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
