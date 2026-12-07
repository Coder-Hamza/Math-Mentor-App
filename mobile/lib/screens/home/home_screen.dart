import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/routes.dart';
import '../../l10n/app_text.dart';
import '../../models/unit.dart';
import '../../providers/auth_provider.dart';
import '../../providers/units_provider.dart';
import '../../widgets/error_view.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_scaffold.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/unit_card.dart';
import '../practice/practice_screen.dart';
import '../progress/progress_screen.dart';
import '../settings/settings_screen.dart';
import '../solver/solver_screen.dart';
import '../../core/theme.dart';

/// Home: bottom navigation with Units, Solver, Practice, Progress and Settings tabs.
///
/// Tabs are built the first time they are opened (so Practice does not fetch questions
/// until the student goes there). Practice keeps its state while switching tabs; Progress
/// shows its cached data instantly and refreshes every time it is opened.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  static const int unitsTab = 0;
  static const int solverTab = 1;
  static const int practiceTab = 2;
  static const int progressTab = 3;
  static const int settingsTab = 4;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = HomeScreen.unitsTab;
  final Set<int> _opened = <int>{HomeScreen.unitsTab};
  int _progressVisits = 0;

  void _select(int tab) {
    setState(() {
      _tab = tab;
      _opened.add(tab);
      if (tab == HomeScreen.progressTab) {
        _progressVisits++;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Android back on the Practice/Progress tab goes to Units instead of closing the app.
    return PopScope<Object?>(
      canPop: _tab == HomeScreen.unitsTab,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) {
          _select(HomeScreen.unitsTab);
        }
      },
      child: _buildScaffold(),
    );
  }

  Widget _buildScaffold() {
    final GlassPalette p = context.palette;
    final AppText t = AppText.of(context);
    return GlassScaffold(
      showAppBar: false,
      body: IndexedStack(
        index: _tab,
        children: <Widget>[
          const UnitsTab(),
          if (_opened.contains(HomeScreen.solverTab))
            const SolverScreen(inTab: true)
          else
            const SizedBox.shrink(),
          if (_opened.contains(HomeScreen.practiceTab))
            PracticeScreen(
              inTab: true,
              onHome: () => _select(HomeScreen.unitsTab),
            )
          else
            const SizedBox.shrink(),
          if (_opened.contains(HomeScreen.progressTab))
            ProgressScreen(key: ValueKey<int>(_progressVisits))
          else
            const SizedBox.shrink(),
          if (_opened.contains(HomeScreen.settingsTab))
            const SettingsScreen()
          else
            const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: GlassBottomBar(
        child: BottomNavigationBar(
          key: const ValueKey<String>('bottom-nav'),
          currentIndex: _tab,
          onTap: _select,
          type: BottomNavigationBarType.fixed, // 5 tabs: keep labels visible
          backgroundColor: Colors.transparent,
          elevation: 0,
          selectedItemColor: p.accent,
          unselectedItemColor: p.textSecondary,
          selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
          items: <BottomNavigationBarItem>[
            BottomNavigationBarItem(
              icon: const Icon(Icons.menu_book_rounded),
              label: t.tabUnits,
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.manage_search_rounded),
              label: t.tabSolver,
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.edit_note_rounded),
              label: t.tabPractice,
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.bar_chart_rounded),
              label: t.tabProgress,
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.settings_rounded),
              label: t.tabSettings,
            ),
          ],
        ),
      ),
    );
  }
}

/// The 12 syllabus units (first tab).
class UnitsTab extends StatefulWidget {
  const UnitsTab({super.key});

  @override
  State<UnitsTab> createState() => _UnitsTabState();
}

class _UnitsTabState extends State<UnitsTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<UnitsProvider>().loadUnits(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final UnitsProvider provider = context.watch<UnitsProvider>();
    final Loadable<List<Unit>> state = provider.units;
    final AppText t = AppText.of(context);
    final String? name = context.select<AuthProvider, String?>(
      (AuthProvider a) => a.user?.firstName,
    );

    final Widget body;
    if (!state.hasData && state.error != null) {
      body = ErrorView(
        error: state.error!,
        onRetry: () => provider.loadUnits(force: true),
      );
    } else if (!state.hasData) {
      body = LoadingWidget(message: t.loadingUnits);
    } else {
      final List<Unit> units = state.data!;
      body = RefreshIndicator(
        onRefresh: () => provider.loadUnits(force: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: <Widget>[
            _Greeting(name: name),
            if (state.error != null)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: ErrorView(
                  error: state.error!,
                  compact: true,
                  onRetry: () => provider.loadUnits(force: true),
                ),
              ),
            for (final Unit unit in units)
              UnitCard(
                key: ValueKey<String>('unit-${unit.id}'),
                unit: unit,
                onTap: () =>
                    Navigator.of(context)
                        .pushNamed(Routes.unit, arguments: unit),
              ),
          ],
        ),
      );
    }

    return GlassScaffold(
      background: false,
      titleWidget: GradientText(
        AppStrings.appName,
        style: Theme.of(context).textTheme.titleLarge.weight(FontWeight.w700),
      ),
      body: body,
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({this.name});

  final String? name;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final AppText t = AppText.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            t.greeting(name),
            style: text.titleLarge.weight(FontWeight.w600),
          ),
          Text(
            t.whichUnit,
            style: text.bodyMedium?.copyWith(
              color: context.palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
