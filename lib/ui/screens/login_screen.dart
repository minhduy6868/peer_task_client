import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../utils/apk_download.dart';
import '../../utils/error_display.dart';
import '../../utils/validators_l10n.dart';
import '../theme/app_colors.dart';
import '../widgets/app_button.dart';
import '../widgets/auth/auth_card.dart';
import '../widgets/auth/auth_header.dart';
import '../widgets/auth/auth_layout.dart';

class LoginScreen extends ConsumerStatefulWidget {
  final bool initialRegisterMode;

  const LoginScreen({super.key, this.initialRegisterMode = false});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _nameController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  late bool _isRegisterMode;
  bool _agreeToTerms = false;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    _isRegisterMode = widget.initialRegisterMode;
  }

  @override
  void didUpdateWidget(covariant LoginScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialRegisterMode != widget.initialRegisterMode) {
      setState(() {
        _isRegisterMode = widget.initialRegisterMode;
        _submitted = false;
        _formKey.currentState?.reset();
      });
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _downloadApk() async {
    final opened = await launchAndroidApkDownload();
    if (!opened && mounted) {
      context.showErrorSnackBar(
        AppLocalizations.of(context)!.downloadAndroidAppFailed,
      );
    }
  }

  Future<void> _submit() async {
    setState(() => _submitted = true);
    if (!_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context)!;
    if (_isRegisterMode && !_agreeToTerms) {
      context.showErrorSnackBar(l10n.termsAgreementRequired);
      return;
    }

    final auth = ref.read(authStateProvider.notifier);
    try {
      if (_isRegisterMode) {
        final name = _nameController.text.trim();
        await auth.register(
          _emailController.text.trim(),
          _passwordController.text,
          name.isEmpty ? null : name,
        );
      } else {
        await auth.login(
          _emailController.text.trim(),
          _passwordController.text,
        );
      }
      if (!mounted) return;
      final result = ref.read(authStateProvider);
      if (result.error != null) {
        context.showErrorSnackBar(result.error!);
      } else if (result.isAuthenticated) {
        final lastWorkspace = ref
            .read(storageServiceProvider)
            .getLastWorkspace();
        if (lastWorkspace != null && lastWorkspace.isNotEmpty) {
          context.go('/workspace/$lastWorkspace/boards');
        } else {
          context.go('/workspaces');
        }
      }
    } catch (error) {
      if (mounted) context.showErrorSnackBar(error);
    }
  }

  void _switchMode() {
    setState(() {
      _isRegisterMode = !_isRegisterMode;
      _submitted = false;
      _passwordController.clear();
      _confirmPasswordController.clear();
      _formKey.currentState?.reset();
    });
  }

  InputDecoration _decoration({required String hint, Widget? suffix}) {
    return InputDecoration(
      hintText: hint,
      suffixIcon: suffix,
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.primaryDark, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
    );
  }

  Widget _fieldLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Text(
      text,
      style: const TextStyle(
        color: AppColors.textPrimary,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final l10n = AppLocalizations.of(context)!;

    return AuthLayout(
      child: AuthCard(
        child: Form(
          key: _formKey,
          autovalidateMode: _submitted
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthHeader(
                title: _isRegisterMode ? l10n.signUp : l10n.signIn,
                subtitle: _isRegisterMode
                    ? l10n.signUpSubtitle
                    : l10n.signInSubtitle,
              ),
              const SizedBox(height: 25),
              if (_submitted && authState.error != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.errorLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    authState.error!,
                    style: const TextStyle(color: AppColors.error),
                  ),
                ),
                const SizedBox(height: 18),
              ],
              if (_isRegisterMode) ...[
                _fieldLabel(l10n.name),
                TextFormField(
                  controller: _nameController,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  decoration: _decoration(hint: l10n.namePlaceholder),
                ),
                const SizedBox(height: 17),
              ],
              _fieldLabel(l10n.email),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                decoration: _decoration(hint: l10n.emailPlaceholder),
                validator: ValidatorsL10n.email(context),
              ),
              const SizedBox(height: 17),
              _fieldLabel(l10n.password),
              TextFormField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                textInputAction: _isRegisterMode
                    ? TextInputAction.next
                    : TextInputAction.done,
                autofillHints: [
                  _isRegisterMode
                      ? AutofillHints.newPassword
                      : AutofillHints.password,
                ],
                onFieldSubmitted: (_) {
                  if (!_isRegisterMode && !authState.isLoading) _submit();
                },
                decoration: _decoration(
                  hint: l10n.passwordPlaceholder,
                  suffix: IconButton(
                    tooltip: _obscurePassword
                        ? l10n.showPassword
                        : l10n.hidePassword,
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
                validator: _isRegisterMode
                    ? ValidatorsL10n.password(context)
                    : ValidatorsL10n.required(context),
              ),
              if (_isRegisterMode) ...[
                const SizedBox(height: 17),
                _fieldLabel(l10n.confirmPassword),
                TextFormField(
                  controller: _confirmPasswordController,
                  obscureText: _obscureConfirmPassword,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.newPassword],
                  onFieldSubmitted: (_) {
                    if (!authState.isLoading) _submit();
                  },
                  decoration: _decoration(
                    hint: l10n.confirmPassword,
                    suffix: IconButton(
                      tooltip: _obscureConfirmPassword
                          ? l10n.showPassword
                          : l10n.hidePassword,
                      icon: Icon(
                        _obscureConfirmPassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () => setState(
                        () =>
                            _obscureConfirmPassword = !_obscureConfirmPassword,
                      ),
                    ),
                  ),
                  validator: ValidatorsL10n.confirmPassword(
                    context,
                    _passwordController.text,
                  ),
                ),
                const SizedBox(height: 13),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _agreeToTerms,
                  activeColor: AppColors.primaryDark,
                  onChanged: (value) =>
                      setState(() => _agreeToTerms = value ?? false),
                  title: Text(
                    l10n.termsAgreement,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ] else ...[
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: authState.isLoading
                        ? null
                        : () => context.push('/forgot-password'),
                    child: Text(l10n.forgotPassword),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                height: 50,
                child: AppButton(
                  key: const Key('auth-submit-button'),
                  label: _isRegisterMode ? l10n.signUp : l10n.signIn,
                  color: AppColors.primaryDark,
                  isFullWidth: true,
                  isLoading: authState.isLoading,
                  onPressed: authState.isLoading ? null : _submit,
                ),
              ),
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      _isRegisterMode
                          ? l10n.alreadyHaveAccount
                          : l10n.dontHaveAccount,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  TextButton(
                    key: const Key('auth-toggle-mode-button'),
                    onPressed: authState.isLoading ? null : _switchMode,
                    child: Text(_isRegisterMode ? l10n.signIn : l10n.signUp),
                  ),
                ],
              ),
              const Divider(height: 30),
              SizedBox(
                height: 46,
                child: AppButton(
                  label: l10n.continueOffline,
                  variant: ButtonVariant.outlined,
                  color: AppColors.primaryDark,
                  isFullWidth: true,
                  onPressed: authState.isLoading
                      ? null
                      : () => context.go('/offline-username'),
                ),
              ),
              if (kIsWeb) ...[
                const SizedBox(height: 9),
                TextButton.icon(
                  onPressed: authState.isLoading ? null : _downloadApk,
                  icon: const Icon(Icons.android_rounded, size: 18),
                  label: Text(l10n.downloadAndroidApp),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
