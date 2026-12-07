import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/routes.dart';
import '../../core/validators.dart';
import '../../l10n/app_text.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_exception.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_scaffold.dart';
import 'auth_widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();
    final AuthProvider auth = context.read<AuthProvider>();
    final bool ok = await auth.login(
      _email.text,
      _password.text,
      AppText.of(context).language,
    );
    if (!mounted) {
      return;
    }
    if (ok) {
      await Navigator.of(context)
          .pushNamedAndRemoveUntil(Routes.home, (_) => false);
    } else if (auth.error?.type == ApiErrorType.emailNotVerified) {
      // The server has just emailed a code (or one sent a moment ago still works).
      auth.clearError();
      await Navigator.of(context).pushNamed(
        Routes.verifyEmail,
        arguments: VerifyEmailRouteArgs(email: _email.text.trim()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider auth = context.watch<AuthProvider>();
    final AppText t = AppText.of(context);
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
                    AuthHeader(subtitle: t.loginSubtitle),
                    if (auth.sessionExpired)
                      FormErrorBox(message: t.sessionExpired),
                    if (auth.error != null)
                      FormErrorBox(message: t.apiError(auth.error!)),
                    TextFormField(
                      key: const ValueKey<String>('login-email'),
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const <String>[AutofillHints.email],
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: t.email,
                        prefixIcon: const Icon(Icons.email_outlined),
                      ),
                      validator: (String? v) => Validators.email(v, t),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: const ValueKey<String>('login-password'),
                      controller: _password,
                      obscureText: _obscure,
                      autofillHints: const <String>[AutofillHints.password],
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: t.password,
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
                      validator: (String? v) =>
                          Validators.requiredPassword(v, t),
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        key: const ValueKey<String>('forgot-password'),
                        onPressed: auth.isBusy
                            ? null
                            : () {
                                auth.clearError();
                                Navigator.of(context).pushNamed(
                                  Routes.forgotPassword,
                                  arguments: _email.text.trim(),
                                );
                              },
                        child: Text(t.forgotPasswordLink),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SubmitButton(
                      key: const ValueKey<String>('login-button'),
                      label: t.login,
                      busy: auth.isBusy,
                      onPressed: _submit,
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: auth.isBusy
                          ? null
                          : () {
                              auth.clearError();
                              Navigator.of(context)
                                  .pushReplacementNamed(Routes.register);
                            },
                      child: Text(t.toRegister),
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
