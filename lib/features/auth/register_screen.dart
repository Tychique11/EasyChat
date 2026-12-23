import 'package:flutter/material.dart';

import 'package:easy_chat/core/l10n/app_strings.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/auth/auth_service.dart';
import 'package:easy_chat/features/auth/auth_validators.dart';
import 'package:easy_chat/features/auth/widgets/auth_widgets.dart';
import 'package:easy_chat/features/profile/language_controller.dart';
import 'package:easy_chat/features/profile/provider_utils.dart';
import 'package:easy_chat/theme/app_theme.dart';
import 'package:easy_chat/theme/easy_chat_chrome.dart';

/// Inscription e-mail / mot de passe (maquettes HTML clair & sombre).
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
      final language = maybeRead<LanguageController>(context);
      if (language != null) {
        final chosen = language.language;
        await language.load(user);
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

    return EasyChatHeaderSheet(
      header: Align(
        alignment: Alignment.centerLeft,
        child: EasyChatHeaderTitle(
          title: strings.registerTitle,
          subtitle: strings.registerSubtitle,
          showBack: true,
          backTooltip: strings.back,
          onBack: _goBack,
        ),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Form(
              key: _formKey,
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null) ...[
                      AuthErrorBanner(message: _error!),
                      const SizedBox(height: 12),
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
                    const SizedBox(height: 12),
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
                    const SizedBox(height: 12),
                    AuthPasswordField(
                      controller: _passwordController,
                      focusNode: _passwordFocus,
                      autofillHints: const [AutofillHints.newPassword],
                      validator: (value) =>
                          AuthValidators.password(value, strings.language),
                      onSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: 12),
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
                          '${strings.haveAccount} ',
                          style: TextStyle(
                            color: context.ecMuted,
                            fontSize: 15,
                          ),
                        ),
                        InkWell(
                          onTap: _loading
                              ? null
                              : () => Navigator.of(
                                    context,
                                  ).pushReplacementNamed(AppRoutes.login),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 2,
                              vertical: 4,
                            ),
                            child: Text(
                              strings.loginButton,
                              style: TextStyle(
                                color: context.ecPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      strings.terms,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: context.ecMuted,
                        fontSize: 13,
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
    );
  }
}
