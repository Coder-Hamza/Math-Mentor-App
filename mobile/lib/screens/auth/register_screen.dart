import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/routes.dart';
import '../../core/validators.dart';
import '../../l10n/app_text.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_scaffold.dart';
import 'auth_widgets.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    // Redraw the password checklist as the student types.
    _password.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();
    final int? resendAfter = await context.read<AuthProvider>().register(
      Validators.tidyName(_name.text),
      _email.text,
      _password.text,
      AppText.of(context).language,
    );
    if (resendAfter != null && mounted) {
      // The account exists but needs the emailed code before the first login.
      await Navigator.of(context).pushNamed(
        Routes.verifyEmail,
        arguments: VerifyEmailRouteArgs(
          email: _email.text.trim(),
          resendAfterSeconds: resendAfter,
        ),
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
                    AuthHeader(subtitle: t.registerSubtitle),
                    if (auth.error != null)
                      FormErrorBox(message: t.apiError(auth.error!)),
                    TextFormField(
                      key: const ValueKey<String>('register-name'),
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      autofillHints: const <String>[AutofillHints.name],
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: t.name,
                        prefixIcon: const Icon(Icons.person_outline),
                      ),
                      validator: (String? v) => Validators.name(v, t),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: const ValueKey<String>('register-email'),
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
                      key: const ValueKey<String>('register-password'),
                      controller: _password,
                      obscureText: _obscure,
                      autofillHints: const <String>[AutofillHints.newPassword],
                      textInputAction: TextInputAction.next,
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
                      validator: (String? v) => Validators.newPassword(v, t),
                    ),
                    PasswordChecklist(password: _password.text),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: const ValueKey<String>('register-confirm'),
                      controller: _confirm,
                      obscureText: _obscure,
                      autofillHints: const <String>[AutofillHints.newPassword],
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: t.confirmPassword,
                        prefixIcon: const Icon(Icons.lock_reset_outlined),
                      ),
                      validator: (String? v) =>
                          Validators.confirmPassword(v, _password.text, t),
                    ),
                    const SizedBox(height: 24),
                    SubmitButton(
                      key: const ValueKey<String>('register-button'),
                      label: t.register,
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
                                  .pushReplacementNamed(Routes.login);
                            },
                      child: Text(t.toLogin),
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
