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
  final String? redirectAfterAuth;

  const LoginScreen({
    super.key,
    this.initialRegisterMode = false,
    this.redirectAfterAuth,
  });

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
      _setMode(widget.initialRegisterMode);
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
        final redirect = widget.redirectAfterAuth;
        if (redirect != null &&
            redirect.startsWith('/') &&
            !redirect.startsWith('//')) {
          context.go(redirect);
          return;
        }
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

  void _setMode(bool register) {
    if (_isRegisterMode == register) return;
    setState(() {
      _isRegisterMode = register;
      _submitted = false;
      _emailController.clear();
      _passwordController.clear();
      _confirmPasswordController.clear();
      _nameController.clear();
      _agreeToTerms = false;
      _formKey.currentState?.reset();
    });
  }

  void _switchMode() => _setMode(!_isRegisterMode);

  InputDecoration _decoration({
    required BuildContext context,
    required String hint,
    required IconData prefixIcon,
    Widget? suffix,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fillColor = isDark
        ? const Color(0xFF1F2133)
        : const Color(0xFFF8F9FC);
    final borderColor = isDark
        ? const Color(0xFF2E3148)
        : const Color(0xFFDCE1EE);
    final hintColor = isDark
        ? const Color(0xFF7F84A3)
        : const Color(0xFF94A3B8);
    final iconColor = isDark
        ? const Color(0xFF9498B8)
        : const Color(0xFF64748B);
    final focusColor = isDark ? const Color(0xFF7C6FFF) : AppColors.primaryDark;

    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: hintColor, fontSize: 13.5),
      prefixIcon: Icon(prefixIcon, size: 18, color: iconColor),
      suffixIcon: suffix,
      filled: true,
      fillColor: fillColor,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: focusColor, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.error, width: 1.6),
      ),
    );
  }

  Widget _fieldLabel(BuildContext context, String text) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Text(
        text,
        style: TextStyle(
          color: isDark ? const Color(0xFFE2E5F3) : const Color(0xFF1E293B),
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildModeSwitcher(
    BuildContext context,
    AppLocalizations l10n,
    bool isLoading,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final trackColor = isDark
        ? const Color(0xFF11121E)
        : const Color(0xFFF1F3F9);
    final activeBg = isDark ? const Color(0xFF282B42) : Colors.white;
    final activeText = isDark
        ? const Color(0xFFF5F6FC)
        : const Color(0xFF16142A);
    final inactiveText = isDark
        ? const Color(0xFF8E92B2)
        : const Color(0xFF64748B);

    Widget tab(String label, bool selected, VoidCallback onTap) {
      return Expanded(
        child: InkWell(
          onTap: isLoading ? null : onTap,
          borderRadius: BorderRadius.circular(8),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: selected ? activeBg : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.22 : 0.06,
                        ),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? activeText : inactiveText,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          tab(l10n.signIn, !_isRegisterMode, () => _setMode(false)),
          tab(l10n.signUp, _isRegisterMode, () => _setMode(true)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inputTextColor = isDark
        ? const Color(0xFFF5F6FC)
        : const Color(0xFF16142A);
    final mutedTextColor = isDark
        ? const Color(0xFF9EA2BE)
        : const Color(0xFF64748B);
    final dividerColor = isDark
        ? const Color(0xFF2B2D42)
        : const Color(0xFFE5E7F0);
    final iconColor = isDark
        ? const Color(0xFF9EA2BE)
        : const Color(0xFF64748B);
    final fieldGap = _isRegisterMode ? 11.0 : 14.0;

    return AuthLayout(
      child: AuthCard(
        child: Form(
          key: _formKey,
          autovalidateMode: _submitted
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
          child: Column(
            key: ValueKey(_isRegisterMode ? 'register-form' : 'login-form'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildModeSwitcher(context, l10n, authState.isLoading),
              const SizedBox(height: 16),
              AuthHeader(
                title: _isRegisterMode ? l10n.signUp : l10n.signIn,
                subtitle: _isRegisterMode
                    ? l10n.signUpSubtitle
                    : l10n.signInSubtitle,
              ),
              SizedBox(height: _isRegisterMode ? 14 : 18),
              if (_submitted && authState.error != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(
                      alpha: isDark ? 0.16 : 0.1,
                    ),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.error.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    authState.error!,
                    style: TextStyle(
                      color: isDark ? const Color(0xFFFCA5A5) : AppColors.error,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (_isRegisterMode) ...[
                _fieldLabel(context, l10n.name),
                TextFormField(
                  key: const ValueKey('register-name-field'),
                  controller: _nameController,
                  style: TextStyle(color: inputTextColor, fontSize: 14),
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  decoration: _decoration(
                    context: context,
                    hint: l10n.namePlaceholder,
                    prefixIcon: Icons.person_outline_rounded,
                  ),
                ),
                SizedBox(height: fieldGap),
              ],
              _fieldLabel(context, l10n.email),
              TextFormField(
                key: ValueKey(
                  _isRegisterMode ? 'register-email-field' : 'login-email-field',
                ),
                controller: _emailController,
                style: TextStyle(color: inputTextColor, fontSize: 14),
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                decoration: _decoration(
                  context: context,
                  hint: l10n.emailPlaceholder,
                  prefixIcon: Icons.mail_outline_rounded,
                ),
                validator: ValidatorsL10n.email(context),
              ),
              SizedBox(height: fieldGap),
              _fieldLabel(context, l10n.password),
              TextFormField(
                key: ValueKey(
                  _isRegisterMode
                      ? 'register-password-field'
                      : 'login-password-field',
                ),
                controller: _passwordController,
                style: TextStyle(color: inputTextColor, fontSize: 14),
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
                  context: context,
                  hint: l10n.passwordPlaceholder,
                  prefixIcon: Icons.lock_outline_rounded,
                  suffix: IconButton(
                    tooltip: _obscurePassword
                        ? l10n.showPassword
                        : l10n.hidePassword,
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 18,
                      color: iconColor,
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
                SizedBox(height: fieldGap),
                _fieldLabel(context, l10n.confirmPassword),
                TextFormField(
                  key: const ValueKey('register-confirm-password-field'),
                  controller: _confirmPasswordController,
                  style: TextStyle(color: inputTextColor, fontSize: 14),
                  obscureText: _obscureConfirmPassword,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.newPassword],
                  onFieldSubmitted: (_) {
                    if (!authState.isLoading) _submit();
                  },
                  decoration: _decoration(
                    context: context,
                    hint: l10n.confirmPassword,
                    prefixIcon: Icons.verified_user_outlined,
                    suffix: IconButton(
                      tooltip: _obscureConfirmPassword
                          ? l10n.showPassword
                          : l10n.hidePassword,
                      icon: Icon(
                        _obscureConfirmPassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 18,
                        color: iconColor,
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
                const SizedBox(height: 6),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _agreeToTerms,
                  activeColor: AppColors.primaryDark,
                  checkColor: Colors.white,
                  onChanged: (value) =>
                      setState(() => _agreeToTerms = value ?? false),
                  title: Text(
                    l10n.termsAgreement,
                    style: TextStyle(fontSize: 12, color: mutedTextColor),
                  ),
                ),
              ] else ...[
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: authState.isLoading
                        ? null
                        : () => context.push('/forgot-password'),
                    child: Text(
                      l10n.forgotPassword,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ),
              ],
              SizedBox(height: _isRegisterMode ? 10 : 14),
              SizedBox(
                height: 44,
                child: AppButton(
                  key: const Key('auth-submit-button'),
                  label: _isRegisterMode ? l10n.signUp : l10n.signIn,
                  color: AppColors.primaryDark,
                  isFullWidth: true,
                  isLoading: authState.isLoading,
                  onPressed: authState.isLoading ? null : _submit,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                runSpacing: 2,
                children: [
                  Text(
                    _isRegisterMode
                        ? l10n.alreadyHaveAccount
                        : l10n.dontHaveAccount,
                    style: TextStyle(color: mutedTextColor, fontSize: 12.5),
                  ),
                  TextButton(
                    key: const Key('auth-toggle-mode-button'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: authState.isLoading ? null : _switchMode,
                    child: Text(
                      _isRegisterMode ? l10n.signIn : l10n.signUp,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1, color: dividerColor),
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  final offlineBtn = SizedBox(
                    height: 40,
                    child: AppButton(
                      label: l10n.continueOffline,
                      variant: ButtonVariant.outlined,
                      color: isDark
                          ? const Color(0xFFA79BFF)
                          : AppColors.primaryDark,
                      isFullWidth: true,
                      onPressed: authState.isLoading
                          ? null
                          : () => context.go('/offline-username'),
                    ),
                  );
                  if (!kIsWeb) return offlineBtn;

                  final apkBtn = SizedBox(
                    height: 40,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        side: BorderSide(color: dividerColor),
                        foregroundColor: mutedTextColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: authState.isLoading ? null : _downloadApk,
                      icon: const Icon(Icons.android_rounded, size: 17),
                      label: Text(
                        l10n.downloadAndroidApp,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  );

                  if (constraints.maxWidth < 380) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        offlineBtn,
                        const SizedBox(height: 8),
                        apkBtn,
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(child: offlineBtn),
                      const SizedBox(width: 10),
                      Flexible(child: apkBtn),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
