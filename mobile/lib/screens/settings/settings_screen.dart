import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../l10n/app_language.dart';
import '../../l10n/app_text.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../providers/language_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/storage_service.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_scaffold.dart';
import '../../widgets/motion.dart';

/// Settings tab: account, dark mode, app language, clearing the question history,
/// about the app, and logout.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, this.inTab = true});

  /// Shown as a Home tab (the Home screen paints the background).
  final bool inTab;

  Future<void> _confirmLogout(BuildContext context) async {
    final AppText t = AppText.of(context);
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(t.logoutTitle),
        content: Text(t.logoutBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const ValueKey<String>('logout-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(t.logout),
          ),
        ],
      ),
    );
    if ((confirmed ?? false) && context.mounted) {
      // The app root reacts to the status change and opens the login screen.
      await context.read<AuthProvider>().logout();
    }
  }

  Future<void> _confirmClearHistory(BuildContext context) async {
    final AppText t = AppText.of(context);
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(t.clearHistoryTitle),
        content: Text(t.clearHistoryBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const ValueKey<String>('clear-history-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(t.clear),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false) || !context.mounted) {
      return;
    }
    await context.read<StorageService>().clearRecentQuestions();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.historyCleared)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppText t = AppText.of(context);
    final GlassPalette p = context.palette;
    final ThemeProvider theme = context.watch<ThemeProvider>();
    final LanguageProvider languages = context.watch<LanguageProvider>();
    final User? user = context.select<AuthProvider, User?>(
      (AuthProvider a) => a.user,
    );

    return GlassScaffold(
      background: !inTab,
      title: t.settings,
      body: ListView(
        key: const ValueKey<String>('settings-list'),
        padding: const EdgeInsets.only(bottom: 32),
        children: <Widget>[
          if (user != null) _AccountCard(user: user),
          SectionHeader(t.appearance, icon: Icons.palette_outlined),
          _Group(
            children: <Widget>[
              SwitchListTile(
                key: const ValueKey<String>('settings-dark-mode'),
                secondary: Icon(
                  theme.isDarkMode ? Icons.dark_mode : Icons.light_mode,
                  color: p.accent,
                ),
                title: Text(t.darkMode),
                subtitle: Text(t.darkModeHint),
                value: theme.isDarkMode,
                onChanged: theme.setDarkMode,
              ),
            ],
          ),
          SectionHeader(t.languageSection, icon: Icons.translate_rounded),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Text(
              t.languageHint,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: p.textSecondary),
            ),
          ),
          _Group(
            children: <Widget>[
              for (final AppLanguage language in AppLanguage.values)
                ListTile(
                  key: ValueKey<String>(
                    'settings-language-${language.apiValue}',
                  ),
                  title: Text(language.nativeName),
                  trailing: language == languages.language
                      ? Icon(Icons.check_circle_rounded, color: p.accent)
                      : Icon(Icons.circle_outlined, color: p.textSecondary),
                  selected: language == languages.language,
                  onTap: () => languages.setLanguage(language),
                ),
            ],
          ),
          SectionHeader(t.dataSection, icon: Icons.storage_rounded),
          _Group(
            children: <Widget>[
              ListTile(
                key: const ValueKey<String>('settings-clear-history'),
                leading: Icon(Icons.history_rounded, color: p.accent),
                title: Text(t.clearHistory),
                subtitle: Text(t.clearHistoryHint),
                onTap: () => _confirmClearHistory(context),
              ),
            ],
          ),
          SectionHeader(t.about, icon: Icons.info_outline_rounded),
          _Group(
            children: <Widget>[
              ListTile(
                key: const ValueKey<String>('settings-about'),
                leading: Icon(Icons.functions_rounded, color: p.accent),
                title: const Text(AppStrings.appName),
                subtitle: Text(
                  '${t.version(AppStrings.version)} · ${t.tagline}',
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text(
                  t.aboutNote,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: p.textSecondary),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
            child: OutlinedButton.icon(
              key: const ValueKey<String>('logout-button'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                foregroundColor: p.error,
                side: BorderSide(color: p.error),
              ),
              onPressed: () => _confirmLogout(context),
              icon: const Icon(Icons.logout_rounded),
              label: Text(t.logout),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.user});

  final User user;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final String initial = user.name.trim().isEmpty
        ? '?'
        : user.name.trim()[0].toUpperCase();
    return Appear(
      child: GlassCard(
        key: const ValueKey<String>('settings-account'),
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Row(
          children: <Widget>[
            GradientCircle(
              size: 52,
              child: Text(
                initial,
                style: text.titleLarge.weight(
                  FontWeight.w700,
                  color: context.palette.onAccent,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    user.name,
                    style: text.titleMedium.weight(FontWeight.w600),
                  ),
                  Text(
                    user.email,
                    // Emails are always left-to-right, even in Urdu.
                    textDirection: TextDirection.ltr,
                    style: text.bodySmall?.copyWith(
                      color: context.palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A glass card holding a few list tiles.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      blur: false,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: children),
    );
  }
}
