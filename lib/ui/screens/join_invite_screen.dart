import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../models/api_error.dart';
import '../../providers/app_providers.dart';
import '../../utils/error_display.dart';
import '../theme/app_colors.dart';
import '../widgets/auth/auth_card.dart';
import '../widgets/auth/auth_layout.dart';

class JoinInviteScreen extends ConsumerStatefulWidget {
  final String token;

  const JoinInviteScreen({super.key, required this.token});

  @override
  ConsumerState<JoinInviteScreen> createState() => _JoinInviteScreenState();
}

class _JoinInviteScreenState extends ConsumerState<JoinInviteScreen> {
  bool _loading = true;
  bool _joining = false;
  String? _workspaceName;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAndJoin();
  }

  Future<void> _loadAndJoin() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(apiServiceProvider);
      final info = await api.getInviteInfo(widget.token);
      if (!mounted) return;
      setState(() {
        _workspaceName = info['workspaceName'] as String?;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is ApiError
            ? e.userMessage
            : (Localizations.localeOf(context).languageCode == 'en'
                  ? 'Invite link is invalid or has expired.'
                  : 'Liên kết mời không hợp lệ hoặc đã hết hạn.');
      });
    }
  }

  Future<void> _joinNow() async {
    if (_joining) return;
    setState(() {
      _joining = true;
      _error = null;
    });
    try {
      final api = ref.read(apiServiceProvider);
      final workspaceId = await api.joinWorkspace(widget.token);
      ref.invalidate(workspacesProvider);
      if (!mounted) return;
      if (workspaceId != null && workspaceId.isNotEmpty) {
        await ref.read(storageServiceProvider).saveLastWorkspace(workspaceId);
        if (!mounted) return;
        context.showSuccessMessage(
          AppLocalizations.of(context)!.joinedSuccessfully,
        );
        context.go('/workspace/$workspaceId/boards');
      } else {
        context.go('/workspaces');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _joining = false;
        _error = e is ApiError
            ? e.userMessage
            : (Localizations.localeOf(context).languageCode == 'en'
                  ? 'Could not join workspace. Please try again.'
                  : 'Không thể tham gia workspace. Vui lòng thử lại.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isVi = Localizations.localeOf(context).languageCode != 'en';
    final textColor = isDark
        ? const Color(0xFFF5F6FC)
        : const Color(0xFF16142A);
    final mutedColor = isDark
        ? const Color(0xFF9EA2BE)
        : const Color(0xFF64748B);

    return AuthLayout(
      child: AuthCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.primaryDark.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.group_add_rounded,
                    color: AppColors.primaryDark,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.joinWorkspace,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (_loading)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Column(
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 14),
                    Text(
                      isVi
                          ? 'Đang kiểm tra liên kết mời...'
                          : 'Checking invite link...',
                      style: TextStyle(color: mutedColor, fontSize: 13.5),
                    ),
                  ],
                ),
              )
            else if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: isDark ? 0.16 : 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.error.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  _error!,
                  style: TextStyle(
                    color: isDark ? const Color(0xFFFCA5A5) : AppColors.error,
                    fontSize: 13.5,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => context.go('/workspaces'),
                child: Text(isVi ? 'Về danh sách Workspace' : 'Go to Workspaces'),
              ),
            ] else ...[
              Text(
                isVi
                    ? 'Bạn được mời tham gia không gian làm việc:'
                    : 'You have been invited to join workspace:',
                style: TextStyle(color: mutedColor, fontSize: 13.5),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF1F2133)
                      : const Color(0xFFF6F5FF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFF2E3148)
                        : const Color(0xFFDCD6FF),
                  ),
                ),
                child: Text(
                  _workspaceName ?? 'Workspace',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 46,
                child: FilledButton.icon(
                  onPressed: _joining ? null : _joinNow,
                  icon: _joining
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_rounded, size: 19),
                  label: Text(
                    _joining
                        ? (isVi ? 'Đang tham gia...' : 'Joining...')
                        : l10n.joinWorkspace,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: _joining ? null : () => context.go('/workspaces'),
                child: Text(l10n.cancel),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
