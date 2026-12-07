import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/validators.dart';
import '../../l10n/app_text.dart';
import '../../widgets/glass_card.dart';
import '../splash_screen.dart';

/// "MathMentor AI" header shared by the login and register screens.
class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key, required this.subtitle});

  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
      children: <Widget>[
        const AppLogo(),
        const SizedBox(height: 12),
        GradientText(AppStrings.appName, style: text.headlineSmall),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: text.bodyMedium?.copyWith(
            color: context.palette.textSecondary,
          ),
        ),
        const SizedBox(height: 28),
      ],
    );
  }
}

/// Red box for server-side errors (wrong password, email taken, offline...).
class FormErrorBox extends StatelessWidget {
  const FormErrorBox({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final Color error = context.palette.error;
    return GlassCard(
      key: const ValueKey<String>('form-error'),
      blur: false,
      tint: error,
      borderColor: error.withValues(alpha: 0.6),
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      borderRadius: 16,
      child: Row(
        children: <Widget>[
          Icon(Icons.error_outline_rounded, color: error),
          const SizedBox(width: 8),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}

/// Green box for good news ("a new code has been sent").
class InfoBox extends StatelessWidget {
  const InfoBox({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final Color success = context.palette.success;
    return GlassCard(
      key: const ValueKey<String>('form-info'),
      blur: false,
      tint: success,
      borderColor: success.withValues(alpha: 0.6),
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      borderRadius: 16,
      child: Row(
        children: <Widget>[
          Icon(Icons.check_circle_outline_rounded, color: success),
          const SizedBox(width: 8),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}

/// Live checklist under a new-password field: length, a letter, a number.
class PasswordChecklist extends StatelessWidget {
  const PasswordChecklist({super.key, required this.password});

  final String password;

  @override
  Widget build(BuildContext context) {
    final AppText t = AppText.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 12, top: 8),
      child: Wrap(
        key: const ValueKey<String>('password-checklist'),
        spacing: 14,
        runSpacing: 4,
        children: <Widget>[
          _Rule(
            label: t.ruleLength(ApiConfig.minPasswordLength),
            met: password.length >= ApiConfig.minPasswordLength,
          ),
          _Rule(label: t.ruleLetter, met: Validators.hasLetter(password)),
          _Rule(label: t.ruleDigit, met: Validators.hasDigit(password)),
        ],
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule({required this.label, required this.met});

  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final GlassPalette palette = context.palette;
    final Color color = met ? palette.success : palette.textSecondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Icon(
            met ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
            key: ValueKey<bool>(met),
            size: 16,
            color: color,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
        ),
      ],
    );
  }
}

/// Gradient primary button that shows a spinner and disables itself while [busy].
class SubmitButton extends StatelessWidget {
  const SubmitButton({
    super.key,
    required this.label,
    required this.busy,
    required this.onPressed,
  });

  final String label;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return GradientButton(
      onPressed: busy ? null : onPressed,
      child: busy
          ? SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: context.palette.onAccent,
              ),
            )
          : Text(label),
    );
  }
}
