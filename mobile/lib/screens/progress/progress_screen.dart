import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/routes.dart';
import '../../core/theme.dart';
import '../../l10n/app_text.dart';
import '../../models/progress.dart';
import '../../services/api_exception.dart';
import '../../services/progress_service.dart';
import '../../widgets/error_view.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_scaffold.dart';
import '../../widgets/icon_badge.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/progress_widgets.dart';

/// Points, accuracy, streak, per-unit progress bars and weak topics.
///
/// The last loaded progress (cached in [ProgressService]) is shown immediately;
/// fresh data is fetched in the background with a thin progress bar on top.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  ProgressSummary? _summary;
  List<WeakTopic> _weakTopics = const <WeakTopic>[];
  ApiException? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    final ProgressService service = context.read<ProgressService>();
    _summary = service.cachedSummary;
    _weakTopics = service.cachedWeakTopics ?? const <WeakTopic>[];
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final ProgressService service = context.read<ProgressService>();
    try {
      // Future.wait handles both futures' errors and rethrows the first one.
      final List<Object> results = await Future.wait<Object>(<Future<Object>>[
        service.getProgress(),
        service.getWeakTopics(),
      ]);
      if (mounted) {
        setState(() {
          _summary = results[0] as ProgressSummary;
          _weakTopics = results[1] as List<WeakTopic>;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _error = e);
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _practiseAll() {
    Navigator.of(context)
        .pushNamed(Routes.practice, arguments: const PracticeRouteArgs());
  }

  void _practiseUnit(WeakTopic topic) {
    Navigator.of(context).pushNamed(
      Routes.practice,
      arguments: PracticeRouteArgs(
        unitId: topic.unitId,
        unitNumber: topic.unitNumber,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      background: false,
      title: AppText.of(context).myProgress,
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    final ProgressSummary? summary = _summary;
    if (summary == null && _error != null) {
      return ErrorView(error: _error!, onRetry: _load);
    }
    final AppText t = AppText.of(context);
    if (summary == null) {
      return LoadingWidget(message: t.loadingProgress);
    }
    final TextTheme text = Theme.of(context).textTheme;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        key: const ValueKey<String>('progress-list'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 8, bottom: 24),
        children: <Widget>[
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: ErrorView(error: _error!, compact: true, onRetry: _load),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: ShimmerBar(
                key: ValueKey<String>('progress-refreshing'),
                width: double.infinity,
                height: 4,
              ),
            ),
          if (summary.totalAttempted == 0)
            _EmptyProgress(onPractice: _practiseAll),
          StatsCard(summary: summary),
          SectionHeader(t.unitProgress, icon: Icons.insights_rounded),
          for (final UnitProgress unit in summary.units)
            UnitProgressRow(
              key: ValueKey<String>('unit-progress-${unit.unitId}'),
              progress: unit,
            ),
          SectionHeader(t.weakTopics, icon: Icons.warning_amber_rounded),
          if (_weakTopics.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                summary.totalAttempted == 0 ? t.weakTopicsHint : t.noWeakTopics,
                key: const ValueKey<String>('no-weak-topics'),
                style: text.bodyMedium?.copyWith(
                  color: context.palette.textSecondary,
                ),
              ),
            )
          else
            for (final WeakTopic topic in _weakTopics)
              WeakTopicCard(
                key: ValueKey<String>('weak-topic-${topic.topicId}'),
                topic: topic,
                onPractice: () => _practiseUnit(topic),
              ),
        ],
      ),
    );
  }
}

/// Shown above the (all-zero) stats for a student who has not solved anything yet.
class _EmptyProgress extends StatelessWidget {
  const _EmptyProgress({required this.onPractice});

  final VoidCallback onPractice;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      key: const ValueKey<String>('empty-progress'),
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Padding(
        padding: EdgeInsets.zero,
        child: Column(
          children: <Widget>[
            const IconBadge(icon: Icons.rocket_launch_rounded, size: 64),
            const SizedBox(height: 12),
            Text(
              AppText.of(context).noProgress,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            GradientButton(
              key: const ValueKey<String>('start-practice'),
              onPressed: onPractice,
              icon: const Icon(Icons.edit_note_rounded),
              child: Text(AppText.of(context).startPractice),
            ),
          ],
        ),
      ),
    );
  }
}
