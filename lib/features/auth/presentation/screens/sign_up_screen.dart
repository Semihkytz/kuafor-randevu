import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../shared/widgets/app_button.dart';

/// Berber hesabı oluşturma (Supabase Auth, e-posta + şifre). Hesap tek
/// başına yetki vermez: salon kurulunca kullanıcı o salonun yöneticisi olur.
///
/// Supabase'de e-posta onayı açıksa oturum hemen açılmaz; kullanıcıya
/// e-postasını onaylaması söylenir.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({
    super.key,
    required this.onSignedUp,
    required this.onLogin,
    required this.onBack,
  });

  /// Oturum açıldı (e-posta onayı kapalı): salon kurulumuna geçilir.
  final VoidCallback onSignedUp;
  final VoidCallback onLogin;
  final VoidCallback onBack;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  bool _loading = false;
  bool _obscure = true;
  String? _error;
  bool _awaitingConfirmation = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await sl<SupabaseClient>().auth.signUp(
            email: _email.text.trim(),
            password: _password.text,
            // Web'de onay bağlantısı uygulamaya geri dönsün (Supabase'de
            // izinli adreslerde olmalı).
            emailRedirectTo: kIsWeb ? Uri.base.origin : null,
          );
      if (!mounted) return;
      if (response.session != null) {
        widget.onSignedUp();
      } else {
        setState(() => _awaitingConfirmation = true);
      }
    } on AuthException catch (_) {
      setState(() => _error = AppStrings.signUpFailed);
    } catch (_) {
      setState(() => _error = AppStrings.errorLoading);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDark,
      appBar: AppBar(leading: BackButton(onPressed: widget.onBack)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: _awaitingConfirmation ? _confirmation() : _form(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _confirmation() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.mark_email_read_outlined,
            color: AppColors.primary, size: 56),
        const SizedBox(height: 16),
        const Text(
          AppStrings.confirmEmail,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: widget.onLogin,
          child: const Text(AppStrings.haveAccount),
        ),
      ],
    );
  }

  Widget _form() {
    return Form(
      key: _formKey,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.add_business, color: AppColors.primary, size: 48),
            const SizedBox(height: 24),
            Text(
              AppStrings.signUpTitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              AppStrings.signUpHint,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 32),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: AppStrings.email),
              validator: (v) => (v == null || !v.contains('@'))
                  ? AppStrings.invalidEmail
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _password,
              obscureText: _obscure,
              autofillHints: const [AutofillHints.newPassword],
              decoration: InputDecoration(
                labelText: AppStrings.password,
                suffixIcon: IconButton(
                  icon: Icon(_obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              validator: (v) => (v ?? '').length < 8
                  ? AppStrings.passwordTooShort
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _repeat,
              obscureText: _obscure,
              decoration:
                  const InputDecoration(labelText: AppStrings.passwordRepeat),
              onFieldSubmitted: (_) => _submit(),
              validator: (v) =>
                  v != _password.text ? AppStrings.passwordMismatch : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.statusCancelled,
                  fontSize: 13,
                ),
              ),
            ],
            const SizedBox(height: 24),
            AppButton(
              label: AppStrings.signUp,
              isLoading: _loading,
              onPressed: _submit,
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: widget.onLogin,
              child: const Text(AppStrings.haveAccount),
            ),
          ],
        ),
      ),
    );
  }
}
