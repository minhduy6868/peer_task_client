import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';
import '../../theme/app_colors.dart';
import '../app_language_switcher.dart';

class AuthLayout extends StatelessWidget {
  final Widget child;

  const AuthLayout({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0E0F18) : const Color(0xFFF6F7FB);
    final headerBg = isDark
        ? const Color(0xFF0E0F18).withValues(alpha: 0.94)
        : const Color(0xFFF6F7FB).withValues(alpha: 0.94);
    final borderColor = isDark
        ? const Color(0xFF232538)
        : const Color(0xFFE5E7F0);
    final brandTextColor = isDark
        ? const Color(0xFFF5F6FC)
        : const Color(0xFF141226);

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 920;
            final tiny = constraints.maxWidth < 360;
            final compactHeight = constraints.maxHeight < 700;

            return Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: headerBg,
                    border: Border(bottom: BorderSide(color: borderColor)),
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 36 : 18,
                    vertical: compactHeight ? 10 : 14,
                  ),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () => context.go('/'),
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 2,
                            vertical: 3,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF5B4CF0),
                                      Color(0xFF7C6FFF),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(9),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(
                                        0xFF5B4CF0,
                                      ).withValues(alpha: 0.28),
                                      blurRadius: 10,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.grid_view_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                              ),
                              if (!tiny) ...[
                                const SizedBox(width: 10),
                                Text(
                                  'PeerTask',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: brandTextColor,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const Spacer(),
                      const AppLanguageSwitcher(),
                    ],
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, bodyConstraints) {
                      final hPad = wide
                          ? 36.0
                          : (constraints.maxWidth >= 600 ? 24.0 : 14.0);
                      final vPad = compactHeight ? 14.0 : 24.0;
                      return SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          horizontal: hPad,
                          vertical: vPad,
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: (bodyConstraints.maxHeight - vPad * 2)
                                .clamp(0.0, double.infinity),
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: wide ? 1080 : 480,
                              ),
                              child: wide
                                  ? Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Expanded(
                                          flex: 11,
                                          child: _ExecutiveShowcase(
                                            l10n: l10n,
                                            compactHeight: compactHeight,
                                          ),
                                        ),
                                        const SizedBox(width: 32),
                                        Expanded(flex: 10, child: child),
                                      ],
                                    )
                                  : child,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ExecutiveShowcase extends StatelessWidget {
  final AppLocalizations l10n;
  final bool compactHeight;

  const _ExecutiveShowcase({
    required this.l10n,
    required this.compactHeight,
  });

  @override
  Widget build(BuildContext context) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';

    return Container(
      padding: EdgeInsets.all(compactHeight ? 28 : 34),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF14112E), Color(0xFF1F1A4B), Color(0xFF2B2268)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF14112E).withValues(alpha: 0.24),
            blurRadius: 32,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  size: 13,
                  color: Color(0xFFC4B8FF),
                ),
                const SizedBox(width: 6),
                Text(
                  l10n.authShowcaseCaption,
                  style: const TextStyle(
                    color: Color(0xFFE9E5FF),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.1,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: compactHeight ? 14 : 18),
          Text(
            l10n.authShowcaseTitle,
            style: TextStyle(
              color: Colors.white,
              fontSize: compactHeight ? 30 : 34,
              height: 1.15,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.9,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            l10n.authShowcaseBody,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              fontSize: 14,
              height: 1.5,
            ),
          ),
          SizedBox(height: compactHeight ? 20 : 26),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(compactHeight ? 16 : 20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.24),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: const Icon(
                        Icons.space_dashboard_outlined,
                        color: Color(0xFFD9D2FF),
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.authShowcaseBoard,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF22C55E).withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'LIVE',
                        style: TextStyle(
                          color: Color(0xFF86EFAC),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    vertical: compactHeight ? 12 : 14,
                  ),
                  child: Divider(
                    height: 1,
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
                _PreviewRow(
                  number: '01',
                  label: l10n.authShowcaseTaskOne,
                  statusColor: const Color(0xFF4ADE80),
                ),
                const SizedBox(height: 10),
                _PreviewRow(
                  number: '02',
                  label: l10n.authShowcaseTaskTwo,
                  statusColor: const Color(0xFF60A5FA),
                ),
                const SizedBox(height: 10),
                _PreviewRow(
                  number: '03',
                  label: l10n.authShowcaseTaskThree,
                  statusColor: const Color(0xFFC084FC),
                ),
              ],
            ),
          ),
          SizedBox(height: compactHeight ? 16 : 22),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _CapabilityChip(
                icon: Icons.bolt_rounded,
                label: isVi ? 'Đồng bộ thời gian thực' : 'Real-time CRDT Sync',
              ),
              _CapabilityChip(
                icon: Icons.auto_awesome_outlined,
                label: isVi ? 'Trợ lý AI ngữ cảnh' : 'Context-Aware AI',
              ),
              _CapabilityChip(
                icon: Icons.headset_mic_outlined,
                label: 'WebRTC P2P',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CapabilityChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _CapabilityChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: const Color(0xFFC4B8FF)),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.88),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  final String number;
  final String label;
  final Color statusColor;

  const _PreviewRow({
    required this.number,
    required this.label,
    required this.statusColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Text(
            number,
            style: const TextStyle(
              color: Color(0xFFD9D2FF),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFFF3F4FA),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
        ),
      ],
    );
  }
}
