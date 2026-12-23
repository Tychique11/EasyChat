import 'package:flutter/material.dart';

import 'package:easy_chat/core/l10n/app_strings.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/auth/auth_service.dart';
import 'package:easy_chat/features/auth/auth_validators.dart';
import 'package:easy_chat/features/auth/widgets/auth_widgets.dart';
import 'package:easy_chat/features/profile/language_controller.dart';
import 'package:easy_chat/features/profile/provider_utils.dart';

/// Inscription e-mail / mot de passe, fidèle à la maquette « Create your
/// account » (sans la section de connexion sociale, non disponible sur Spark).
class RegisterScreen extends StatelessWidget {
  const RegisterScreen({super.key, this.authService});

  /// Injectable pour les tests ; `null` = `AuthService()` standard.
  final AuthService? authService;

  @override
  Widget build(BuildContext context) {
    return _RegisterForm(authService: authService);
  }
}

class _RegisterForm extends StatefulWidget {
  const _RegisterForm({this.authService});

  final AuthService? authService;

  @override
  State<_RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<_RegisterForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  late final AuthService _auth = widget.authService ?? AuthService();

  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _goBack() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.maybePop();
    } else {
      navigator.pushReplacementNamed(AppRoutes.login);
    }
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
      final user = await _auth.register(
        email: _emailController.text,
        password: _passwordController.text,
        name: _nameController.text,
        language: strings.language,
      );
      if (!mounted) {
        return;
      }
      if (user == null) {
        setState(() {
          _loading = false;
          _error = strings.registerFailed;
        });
        return;
      }
      // Connexion automatique : le compte est actif dès l'inscription.
      final language = maybeRead<LanguageController>(context);
      if (language != null) {
        final chosen = language.language;
        await language.load(user);
        // Conserve la langue choisie avant l'inscription pour le nouveau compte.
        if (chosen != user.preferredLang) {
          await language.setLanguage(chosen);
        }
      }
      if (!mounted) {
        return;
      }
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.profileSetup,
        (route) => false,
        arguments: user,
      );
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
        _error = strings.registerNetwork;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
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
                        child: AuthBackButton(onPressed: _goBack),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        strings.registerTitle,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        strings.registerSubtitle,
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
                        controller: _nameController,
                        hint: strings.displayNameHint,
                        icon: Icons.person_outline_rounded,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.name],
                        validator: (value) =>
                            AuthValidators.name(value, strings.language),
                        onSubmitted: (_) => _emailFocus.requestFocus(),
                      ),
                      const SizedBox(height: 14),
                      AuthTextField(
                        controller: _emailController,
                        hint: strings.emailHint,
                        icon: Icons.mail_outline_rounded,
                        focusNode: _emailFocus,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        validator: (value) =>
                            AuthValidators.email(value, strings.language),
                        onSubmitted: (_) => _passwordFocus.requestFocus(),
                      ),
                      const SizedBox(height: 14),
                      AuthPasswordField(
                        controller: _passwordController,
                        focusNode: _passwordFocus,
                        autofillHints: const [AutofillHints.newPassword],
                        validator: (value) =>
                            AuthValidators.password(value, strings.language),
                        onSubmitted: (_) => _submit(),
                      ),
                      const SizedBox(height: 24),
                      AuthPrimaryButton(
                        label: strings.registerButton,
                        loading: _loading,
                        onPressed: _submit,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            strings.haveAccount,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          TextButton(
                            onPressed: _loading
                                ? null
                                : () => Navigator.of(
                                    context,
                                  ).pushReplacementNamed(AppRoutes.login),
                            child: Text(strings.loginButton),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        strings.terms,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.4,
                        ),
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
