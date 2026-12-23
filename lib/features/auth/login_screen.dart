import 'package:flutter/material.dart';

import 'package:easy_chat/core/l10n/app_strings.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/auth/auth_service.dart';
import 'package:easy_chat/features/auth/auth_validators.dart';
import 'package:easy_chat/features/auth/widgets/auth_widgets.dart';
import 'package:easy_chat/features/profile/language_controller.dart';
import 'package:easy_chat/features/profile/provider_utils.dart';

/// Connexion e-mail / mot de passe.
///
/// Le widget public est volontairement sans paramètre obligatoire ; le
/// formulaire (état, chargement, erreurs) vit dans `_LoginForm`.
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key, this.authService});

  /// Injectable pour les tests ; `null` = `AuthService()` standard.
  final AuthService? authService;

  @override
  Widget build(BuildContext context) {
    return _LoginForm(authService: authService);
  }
}

class _LoginForm extends StatefulWidget {
  const _LoginForm({this.authService});

  final AuthService? authService;

  @override
  State<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<_LoginForm> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();
  late final AuthService _auth = widget.authService ?? AuthService();

  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final strings = AppStrings.of(context);
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _loading = true);
    try {
      final user = await _auth.signIn(
        email: _emailController.text,
        password: _passwordController.text,
        language: strings.language,
      );
      if (!mounted) {
        return;
      }
      if (user == null) {
        setState(() {
          _loading = false;
          _error = strings.loginFailed;
        });
        return;
      }
      final language = maybeRead<LanguageController>(context);
      if (language != null) {
        await language.load(user);
      }
      if (!mounted) {
        return;
      }
      Navigator.of(context).pushReplacementNamed(AppRoutes.feed);
    } on AuthException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = strings.loginNetwork;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _formKey,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: canPop
                            ? AuthBackButton(
                                onPressed: () =>
                                    Navigator.of(context).maybePop(),
                              )
                            : const EasyChatMark(),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        strings.loginTitle,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        strings.loginSubtitle,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 28),
                      if (_error != null) ...[
                        AuthErrorBanner(message: _error!),
                        const SizedBox(height: 16),
                      ],
                      AuthTextField(
                        controller: _emailController,
                        hint: strings.emailHint,
                        icon: Icons.mail_outline_rounded,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [
                          AutofillHints.email,
                          AutofillHints.username,
                        ],
                        validator: (value) =>
                            AuthValidators.email(value, strings.language),
                        onSubmitted: (_) => _passwordFocus.requestFocus(),
                      ),
                      const SizedBox(height: 14),
                      AuthPasswordField(
                        controller: _passwordController,
                        focusNode: _passwordFocus,
                        autofillHints: const [AutofillHints.password],
                        validator: (value) =>
                            AuthValidators.password(value, strings.language),
                        onSubmitted: (_) => _submit(),
                      ),
                      const SizedBox(height: 24),
                      AuthPrimaryButton(
                        label: strings.loginButton,
                        loading: _loading,
                        onPressed: _submit,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            strings.noAccount,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          TextButton(
                            onPressed: _loading
                                ? null
                                : () => Navigator.of(
                                    context,
                                  ).pushNamed(AppRoutes.register),
                            child: Text(strings.registerButton),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
