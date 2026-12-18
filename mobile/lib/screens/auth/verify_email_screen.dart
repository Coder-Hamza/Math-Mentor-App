import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/routes.dart';
import '../../core/theme.dart';
import '../../core/validators.dart';
import '../../l10n/app_text.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_exception.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_scaffold.dart';
import '../../widgets/icon_badge.dart';
import 'auth_widgets.dart';

/// Step 2 of registration (and of logging in with an unverified email): type the
/// 6-digit code from the email. Success signs the student in.
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({
    super.key,
    required this.email,
    this.resendAfterSeconds = 60,
  });

  final String email;

  /// Countdown before "Send a new code" is enabled.
  final int resendAfterSeconds;

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _code = TextEditingController();
  Timer? _timer;
  int _secondsLeft = 0;
  bool _resent = false;

  @override
  void initState() {
    super.initState();
    _startCountdown(widget.resendAfterSeconds);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startCountdown(int seconds) {
    _timer?.cancel();
    setState(() => _secondsLeft = seconds);
    if (seconds <= 0) {
      return;
    }
    // dispose() cancels the timer, so it never ticks on an unmounted screen.
    _timer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 0) {
        timer.cancel();
      }
    });
  }

  Future<void> _verify() async {
    final AuthProvider auth = context.read<AuthProvider>();
    if (auth.isBusy || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _resent = false);
    final bool ok = await auth.verifyEmail(widget.email, _code.text);
    if (ok && mounted) {
      await Navigator.of(context)
          .pushNamedAndRemoveUntil(Routes.home, (_) => false);
    }
  }

  Future<void> _resend() async {
    final AuthProvider auth = context.read<AuthProvider>();
    final int? wait = await auth.resendVerification(
      widget.email,
      AppText.of(context).language,
    );
    if (!mounted) {
      return;
    }
    if (wait != null) {
      _code.clear();
      setState(() => _resent = true);
      _startCountdown(wait);
    } else if (auth.error?.type == ApiErrorType.tooManyCodes) {
      _startCountdown(auth.error?.retryAfterSeconds ?? 60);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider auth = context.watch<AuthProvider>();
    final AppText t = AppText.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final GlassPalette palette = context.palette;
    return GlassScaffold(
      showPreferenceButtons: true,
      body: SafeArea(
        top: false,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: GlassCard(
              key: const ValueKey<String>('auth-card'),
              margin: EdgeInsets.zero,
              padding: const EdgeInsets.all(24),
              borderRadius: 28,
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    AuthHeader(subtitle: t.verifyTitle),
                    const Center(
                      child: IconBadge(
                        icon: Icons.mark_email_read_rounded,
                        size: 64,
                        filled: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      t.verifySubtitle(widget.email),
                      key: const ValueKey<String>('verify-subtitle'),
                      textAlign: TextAlign.center,
                      style: text.bodyLarge,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      t.verifyHint,
                      textAlign: TextAlign.center,
                      style: text.bodySmall?.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (auth.error != null)
                      FormErrorBox(message: t.apiError(auth.error!))
                    else if (_resent)
                      InfoBox(message: t.codeSent),
                    TextFormField(
                      key: const ValueKey<String>('verify-code'),
                      controller: _code,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      autofillHints: const <String>[AutofillHints.oneTimeCode],
                      textAlign: TextAlign.center,
                      maxLength: 6,
                      style: text.headlineSmall?.copyWith(letterSpacing: 10),
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        labelText: t.code,
                        counterText: '',
                        prefixIcon: const Icon(Icons.pin_outlined),
                      ),
                      onChanged: (String v) {
                        if (v.length == 6) {
                          _verify();
                        }
                      },
                      onFieldSubmitted: (_) => _verify(),
                      validator: (String? v) => Validators.code(v, t),
                    ),
                    const SizedBox(height: 24),
                    SubmitButton(
                      key: const ValueKey<String>('verify-button'),
                      label: t.verifyButton,
                      busy: auth.isBusy,
                      onPressed: _verify,
                    ),
                    const SizedBox(height: 12),
                    TextButton.icon(
                      key: const ValueKey<String>('resend-code'),
                      onPressed: auth.isBusy || _secondsLeft > 0
                          ? null
                          : _resend,
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(
                        _secondsLeft > 0
                            ? t.resendIn(_secondsLeft)
                            : t.resendCode,
                      ),
                    ),
                    TextButton(
                      key: const ValueKey<String>('use-another-email'),
                      onPressed: auth.isBusy
                          ? null
                          : () {
                              // Back to the form the student came from
                              // (register or login) to fix the email.
                              auth.clearError();
                              final NavigatorState nav = Navigator.of(context);
                              if (nav.canPop()) {
                                nav.pop();
                              } else {
                                nav.pushReplacementNamed(Routes.register);
                              }
                            },
                      child: Text(t.useAnotherEmail),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
