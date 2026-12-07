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
import 'auth_widgets.dart';

/// "Forgot password?": step 1 asks for the email and sends a code; step 2 takes
/// the code and a new password, then signs the student in.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  /// Pre-filled from the login form.
  final String initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final GlobalKey<FormState> _emailForm = GlobalKey<FormState>();
  final GlobalKey<FormState> _resetForm = GlobalKey<FormState>();
  late final TextEditingController _email = TextEditingController(
    text: widget.initialEmail.trim(),
  );
  final TextEditingController _code = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  bool _codeSent = false;
  bool _resent = false;
  bool _obscure = true;
  Timer? _timer;
  int _secondsLeft = 0;

  @override
  void initState() {
    super.initState();
    _password.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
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

  Future<void> _sendCode({bool again = false}) async {
    final AuthProvider auth = context.read<AuthProvider>();
    if (!again && !(_emailForm.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();
    final int? wait = await auth.forgotPassword(
      _email.text,
      AppText.of(context).language,
    );
    if (!mounted) {
      return;
    }
    if (wait != null) {
      _code.clear();
      setState(() {
        _codeSent = true;
        _resent = again;
      });
      _startCountdown(wait);
    } else if (auth.error?.type == ApiErrorType.tooManyCodes) {
      _startCountdown(auth.error?.retryAfterSeconds ?? 60);
    }
  }

  Future<void> _reset() async {
    final AuthProvider auth = context.read<AuthProvider>();
    if (auth.isBusy || !(_resetForm.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _resent = false);
    final bool ok = await auth.resetPassword(
      _email.text,
      _code.text,
      _password.text,
    );
    if (ok && mounted) {
      await Navigator.of(context)
          .pushNamedAndRemoveUntil(Routes.home, (_) => false);
    }
  }

  void _changeEmail() {
    _timer?.cancel();
    context.read<AuthProvider>().clearError();
    setState(() {
      _codeSent = false;
      _resent = false;
      _secondsLeft = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider auth = context.watch<AuthProvider>();
    final AppText t = AppText.of(context);
    return PopScope(
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (didPop) {
          auth.clearError();
        }
      },
      child: GlassScaffold(
        title: t.forgotTitle,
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
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: _codeSent
                      ? _resetStep(context, auth, t)
                      : _emailStep(context, auth, t),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emailStep(BuildContext context, AuthProvider auth, AppText t) {
    return Form(
      key: _emailForm,
      child: Column(
        key: const ValueKey<String>('forgot-email-step'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const _StepIcon(icon: Icons.lock_reset_rounded),
          Text(
            t.forgotSubtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 20),
          if (auth.error != null)
            FormErrorBox(message: t.apiError(auth.error!)),
          TextFormField(
            key: const ValueKey<String>('forgot-email'),
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const <String>[AutofillHints.email],
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _sendCode(),
            decoration: InputDecoration(
              labelText: t.email,
              prefixIcon: const Icon(Icons.email_outlined),
            ),
            validator: (String? v) => Validators.email(v, t),
          ),
          const SizedBox(height: 24),
          SubmitButton(
            key: const ValueKey<String>('send-code-button'),
            label: t.sendCode,
            busy: auth.isBusy,
            onPressed: _sendCode,
          ),
        ],
      ),
    );
  }

  Widget _resetStep(BuildContext context, AuthProvider auth, AppText t) {
    return Form(
      key: _resetForm,
      child: Column(
        key: const ValueKey<String>('forgot-reset-step'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const _StepIcon(icon: Icons.mark_email_read_outlined),
          Text(
            t.resetSubtitle(_email.text.trim()),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 6),
          Text(
            t.verifyHint,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: context.palette.textSecondary),
          ),
          const SizedBox(height: 20),
          if (auth.error != null)
            FormErrorBox(message: t.apiError(auth.error!))
          else if (_resent)
            InfoBox(message: t.codeSent),
          TextFormField(
            key: const ValueKey<String>('reset-code'),
            controller: _code,
            keyboardType: TextInputType.number,
            autofillHints: const <String>[AutofillHints.oneTimeCode],
            textAlign: TextAlign.center,
            maxLength: 6,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(letterSpacing: 10),
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
            ],
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: t.code,
              counterText: '',
              prefixIcon: const Icon(Icons.pin_outlined),
            ),
            validator: (String? v) => Validators.code(v, t),
          ),
          const SizedBox(height: 14),
          TextFormField(
            key: const ValueKey<String>('reset-password'),
            controller: _password,
            obscureText: _obscure,
            autofillHints: const <String>[AutofillHints.newPassword],
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: t.newPassword,
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                tooltip: _obscure ? t.showPassword : t.hidePassword,
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            validator: (String? v) => Validators.newPassword(v, t),
          ),
          PasswordChecklist(password: _password.text),
          const SizedBox(height: 14),
          TextFormField(
            key: const ValueKey<String>('reset-confirm'),
            controller: _confirm,
            obscureText: _obscure,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _reset(),
            decoration: InputDecoration(
              labelText: t.confirmPassword,
              prefixIcon: const Icon(Icons.lock_reset_outlined),
            ),
            validator: (String? v) =>
                Validators.confirmPassword(v, _password.text, t),
          ),
          const SizedBox(height: 24),
          SubmitButton(
            key: const ValueKey<String>('save-password-button'),
            label: t.savePassword,
            busy: auth.isBusy,
            onPressed: _reset,
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            key: const ValueKey<String>('reset-resend'),
            onPressed: auth.isBusy || _secondsLeft > 0
                ? null
                : () => _sendCode(again: true),
            icon: const Icon(Icons.refresh_rounded),
            label: Text(
              _secondsLeft > 0 ? t.resendIn(_secondsLeft) : t.resendCode,
            ),
          ),
          TextButton(
            key: const ValueKey<String>('reset-change-email'),
            onPressed: auth.isBusy ? null : _changeEmail,
            child: Text(t.changeEmail),
          ),
        ],
      ),
    );
  }
}

class _StepIcon extends StatelessWidget {
  const _StepIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Center(
        child: GradientCircle(
          size: 64,
          child: Icon(icon, color: context.palette.onAccent, size: 32),
        ),
      ),
    );
  }
}
