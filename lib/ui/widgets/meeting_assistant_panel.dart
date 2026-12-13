import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/meeting_ai_provider.dart';
import '../../utils/error_display.dart';
import '../theme/app_colors.dart';
import 'app_button.dart';
import 'app_toast.dart';

enum MeetingAssistantMode { full, planner, chat }

class MeetingAssistantPanel extends ConsumerStatefulWidget {
  final String boardId;
  final List<Map<String, dynamic>> discussionNotes;
  final List<String> onlineMembers;
  final String? boardName;
  final int? taskCount;
  final bool canEdit;
  final void Function(MeetingActionItem) onReviewTask;
  final void Function(String)? onSaveNote;
  final MeetingAssistantMode mode;

  const MeetingAssistantPanel({
    super.key,
    required this.boardId,
    required this.discussionNotes,
    this.onlineMembers = const [],
    this.boardName,
    this.taskCount,
    required this.canEdit,
    required this.onReviewTask,
    this.onSaveNote,
    this.mode = MeetingAssistantMode.full,
  });

  @override
  ConsumerState<MeetingAssistantPanel> createState() =>
      _MeetingAssistantPanelState();
}

class _MeetingAssistantPanelState extends ConsumerState<MeetingAssistantPanel> {
  final _content = TextEditingController();
  final _chat = TextEditingController();
  final _chatScroll = ScrollController();
  bool _isTranscript = false;
  bool _research = false;

  @override
  void dispose() {
    _content.dispose();
    _chat.dispose();
    _chatScroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_chatScroll.hasClients) {
        _chatScroll.animateTo(
          _chatScroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _importNotes() {
    final l10n = AppLocalizations.of(context)!;
    if (widget.discussionNotes.isEmpty) {
      AppToast.show(context, message: l10n.meetingNoDiscussionNotes);
      return;
    }
    final lines = widget.discussionNotes
        .map((note) {
          final author = (note['authorName'] ?? '').toString();
          final text = (note['text'] ?? '').toString().trim();
          return author.isEmpty ? text : '$author: $text';
        })
        .where((line) => line.trim().isNotEmpty)
        .toList();
    final value = lines.join('\n');
    if (value.length > 12000) {
      AppToast.show(
        context,
        message: l10n.meetingInputTooLong,
        type: ToastType.warning,
      );
      return;
    }
    setState(() {
      _isTranscript = true;
      _content.text = value;
    });
    AppToast.show(context, message: l10n.meetingNotesImported(lines.length));
  }

  Future<void> _createPlan() async {
    final l10n = AppLocalizations.of(context)!;
    final value = _content.text.trim();
    if (value.isEmpty) {
      AppToast.show(
        context,
        message: l10n.meetingInputRequired,
        type: ToastType.warning,
      );
      return;
    }
    if (value.length > 12000) {
      AppToast.show(
        context,
        message: l10n.meetingInputTooLong,
        type: ToastType.warning,
      );
      return;
    }
    try {
      await ref
          .read(meetingAiProvider(widget.boardId).notifier)
          .createPlan(
            text: value,
            isTranscript: _isTranscript,
            language: Localizations.localeOf(context).languageCode == 'en'
                ? 'en'
                : 'vi',
            discussionNotes: widget.discussionNotes,
            onlineMembers: widget.onlineMembers,
          );
    } catch (error) {
      if (mounted) context.showErrorSnackBar(error);
    }
  }

  Future<void> _sendChat([String? presetPrompt]) async {
    final value = (presetPrompt ?? _chat.text).trim();
    if (value.isEmpty) return;
    if (presetPrompt == null) _chat.clear();
    _scrollToBottom();
    try {
      await ref
          .read(meetingAiProvider(widget.boardId).notifier)
          .sendMessage(
            content: value,
            language: Localizations.localeOf(context).languageCode == 'en'
                ? 'en'
                : 'vi',
            research: _research,
            discussionNotes: widget.discussionNotes,
            onlineMembers: widget.onlineMembers,
          );
      _scrollToBottom();
    } catch (error) {
      if (presetPrompt == null) _chat.text = value;
      if (mounted) context.showErrorSnackBar(error);
    }
  }

  Future<void> _copyText(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      AppToast.show(
        context,
        message: AppLocalizations.of(context)!.meetingCopied,
      );
    }
  }

  String _answerWithSources(MeetingChatMessage message) => [
    message.content,
    if (message.sources.isNotEmpty) ...[
      '',
      ...message.sources.map((source) => '${source.title}: ${source.url}'),
    ],
  ].join('\n');

  Future<void> _openSource(MeetingSource source) async {
    final uri = Uri.tryParse(source.url);
    if (uri == null ||
        uri.scheme != 'https' ||
        !['vi.wikipedia.org', 'en.wikipedia.org'].contains(uri.host)) {
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  String _planText(MeetingPlan plan, AppLocalizations l10n) {
    final lines = <String>[
      l10n.meetingSummary,
      plan.summary,
      if (plan.decisions.isNotEmpty) ...[
        '',
        l10n.meetingDecisions,
        ...plan.decisions.map((decision) => '• $decision'),
      ],
      if (plan.actionItems.isNotEmpty) ...[
        '',
        l10n.meetingActionItems,
        ...plan.actionItems.map((item) {
          final details = [
            if (item.owner.isNotEmpty) item.owner,
            if (item.dueDate.isNotEmpty) item.dueDate,
          ].join(' · ');
          return '• ${item.title}${details.isEmpty ? '' : ' ($details)'}'
              '${item.description.isEmpty ? '' : '\n  ${item.description}'}';
        }),
      ],
    ];
    return lines.join('\n').trim();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(meetingAiProvider(widget.boardId));
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? const Color(0xFF171825) : Colors.white;
    final border = isDark ? const Color(0xFF2A2C40) : const Color(0xFFE5E7F0);
    final text = isDark ? const Color(0xFFF3F4FA) : const Color(0xFF1E1B3A);
    final muted = isDark ? const Color(0xFF9498B8) : const Color(0xFF64748B);

    if (state.isChatting && state.messages.isNotEmpty) {
      _scrollToBottom();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (widget.mode == MeetingAssistantMode.chat) {
          return _buildDockedChat(
            l10n: l10n,
            state: state,
            isDark: isDark,
            surface: surface,
            border: border,
            text: text,
            muted: muted,
          );
        }

        final input = _inputSection(
          l10n,
          state,
          isDark: isDark,
          surface: surface,
          border: border,
          text: text,
          muted: muted,
          compact: widget.mode == MeetingAssistantMode.planner,
        );
        final output = _planSection(
          l10n,
          state,
          isDark: isDark,
          surface: surface,
          border: border,
          text: text,
          muted: muted,
          compact: widget.mode == MeetingAssistantMode.planner,
        );

        if (widget.mode == MeetingAssistantMode.planner) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [input, const SizedBox(height: 12), output],
            ),
          );
        }

        final sideBySide = constraints.maxWidth >= 780;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF28254A)
                              : AppColors.primarySubtle,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.auto_awesome_outlined,
                          color: isDark
                              ? const Color(0xFFC4B8FF)
                              : AppColors.primaryDark,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          l10n.meetingAssistant,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: text,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.meetingAssistantSubtitle,
                    style: TextStyle(color: muted),
                  ),
                  const SizedBox(height: 20),
                  if (sideBySide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: input),
                        const SizedBox(width: 16),
                        Expanded(child: output),
                      ],
                    )
                  else ...[
                    input,
                    const SizedBox(height: 16),
                    output,
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 360,
                    child: _panel(
                      surface: surface,
                      border: border,
                      padding: EdgeInsets.zero,
                      child: _buildDockedChat(
                        l10n: l10n,
                        state: state,
                        isDark: isDark,
                        surface: surface,
                        border: border,
                        text: text,
                        muted: muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _panel({
    required Widget child,
    required Color surface,
    required Color border,
    EdgeInsetsGeometry padding = const EdgeInsets.all(16),
  }) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: surface,
      border: Border.all(color: border),
      borderRadius: BorderRadius.circular(12),
    ),
    child: child,
  );

  Widget _sectionTitle(String value, Color text) => Text(
    value,
    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: text),
  );

  InputDecoration _inputDecoration({
    required String hint,
    required bool isDark,
    required Color border,
    required Color muted,
  }) {
    final fill = isDark ? const Color(0xFF1F2133) : const Color(0xFFF8F9FC);
    final focus = isDark ? const Color(0xFF7C6FFF) : AppColors.primaryDark;
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: muted, fontSize: 13),
      filled: true,
      fillColor: fill,
      isDense: true,
      alignLabelWithHint: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: focus, width: 1.5),
      ),
    );
  }

  Widget _inputSection(
    AppLocalizations l10n,
    MeetingAiState state, {
    required bool isDark,
    required Color surface,
    required Color border,
    required Color text,
    required Color muted,
    bool compact = false,
  }) {
    return _panel(
      surface: surface,
      border: border,
      padding: EdgeInsets.all(compact ? 14 : 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(l10n.meetingInputLabel, text),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: Text(
                  l10n.meetingIdea,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: !_isTranscript ? Colors.white : text,
                  ),
                ),
                selected: !_isTranscript,
                selectedColor: AppColors.primaryDark,
                backgroundColor: isDark
                    ? const Color(0xFF232538)
                    : const Color(0xFFF1F3F9),
                side: BorderSide(color: border),
                showCheckmark: false,
                onSelected: (_) => setState(() => _isTranscript = false),
              ),
              ChoiceChip(
                label: Text(
                  l10n.meetingNotesMode,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _isTranscript ? Colors.white : text,
                  ),
                ),
                selected: _isTranscript,
                selectedColor: AppColors.primaryDark,
                backgroundColor: isDark
                    ? const Color(0xFF232538)
                    : const Color(0xFFF1F3F9),
                side: BorderSide(color: border),
                showCheckmark: false,
                onSelected: (_) => setState(() => _isTranscript = true),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('meeting-content-input'),
            controller: _content,
            style: TextStyle(color: text, fontSize: 13.5, height: 1.45),
            maxLines: compact ? 5 : 8,
            minLines: compact ? 4 : 6,
            maxLength: 12000,
            decoration: _inputDecoration(
              hint: _isTranscript
                  ? l10n.meetingTranscriptHint
                  : l10n.meetingIdeaHint,
              isDark: isDark,
              border: border,
              muted: muted,
            ).copyWith(counterStyle: TextStyle(fontSize: 11, color: muted)),
          ),
          if (widget.discussionNotes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: _importNotes,
                icon: const Icon(Icons.notes_rounded, size: 16),
                label: Text(
                  l10n.meetingImportNotes,
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ),
          const SizedBox(height: 10),
          AppButton(
            key: const Key('meeting-plan-button'),
            label: state.isPlanning
                ? l10n.meetingPlanning
                : l10n.meetingPlanAction,
            icon: Icons.auto_awesome_outlined,
            color: AppColors.primaryDark,
            isLoading: state.isPlanning,
            isFullWidth: true,
            onPressed: state.isPlanning ? null : _createPlan,
          ),
          const SizedBox(height: 8),
          Text(
            l10n.meetingSuggestionsDisclaimer,
            style: TextStyle(fontSize: 11.5, color: muted),
          ),
        ],
      ),
    );
  }

  Widget _planSection(
    AppLocalizations l10n,
    MeetingAiState state, {
    required bool isDark,
    required Color surface,
    required Color border,
    required Color text,
    required Color muted,
    bool compact = false,
  }) {
    final plan = state.plan;
    return _panel(
      surface: surface,
      border: border,
      padding: EdgeInsets.all(compact ? 14 : 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _sectionTitle(l10n.meetingPlanAction, text)),
              if (plan != null) ...[
                IconButton(
                  tooltip: l10n.copy,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _copyText(_planText(plan, l10n)),
                  icon: Icon(Icons.copy_rounded, size: 16, color: muted),
                ),
                if (widget.canEdit && widget.onSaveNote != null)
                  TextButton.icon(
                    key: const Key('meeting-save-plan-note'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => widget.onSaveNote!(_planText(plan, l10n)),
                    icon: const Icon(Icons.sticky_note_2_outlined, size: 15),
                    label: Text(
                      l10n.meetingSaveToCanvas,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          if (plan == null)
            Padding(
              padding: EdgeInsets.symmetric(vertical: compact ? 22 : 40),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.fact_check_outlined,
                      size: 32,
                      color: isDark
                          ? const Color(0xFF6B6E94)
                          : AppColors.primaryLight,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.meetingPlanEmpty,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: muted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            _resultHeading(l10n.meetingSummary, isDark),
            Text(
              plan.summary,
              style: TextStyle(color: text, fontSize: 13.5, height: 1.5),
            ),
            Divider(height: 24, color: border),
            _resultHeading(l10n.meetingDecisions, isDark),
            if (plan.decisions.isEmpty)
              Text(
                l10n.meetingNoDecisions,
                style: TextStyle(color: muted, fontSize: 13),
              )
            else
              ...plan.decisions.map(
                (decision) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: isDark
                            ? const Color(0xFF9F8CFF)
                            : AppColors.primaryDark,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          decision,
                          style: TextStyle(color: text, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Divider(height: 24, color: border),
            _resultHeading(l10n.meetingActionItems, isDark),
            if (plan.actionItems.isEmpty)
              Text(
                l10n.meetingNoActions,
                style: TextStyle(color: muted, fontSize: 13),
              )
            else
              ...plan.actionItems.map(
                (item) => _actionItem(l10n, item, isDark, text, muted, border),
              ),
          ],
        ],
      ),
    );
  }

  Widget _resultHeading(String label, bool isDark) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: isDark ? const Color(0xFFC4B8FF) : AppColors.primaryDark,
      ),
    ),
  );

  Widget _actionItem(
    AppLocalizations l10n,
    MeetingActionItem item,
    bool isDark,
    Color text,
    Color muted,
    Color border,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1F2133) : const Color(0xFFF6F5FF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.title,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              color: text,
            ),
          ),
          if (item.description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              item.description,
              style: TextStyle(fontSize: 12.5, color: muted, height: 1.4),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            '${l10n.meetingSuggestedOwner}: ${item.owner.isEmpty ? l10n.meetingUnknownOwner : item.owner}'
            ' · ${l10n.meetingDue}: ${item.dueDate.isEmpty ? l10n.meetingUnknownDue : item.dueDate}',
            style: TextStyle(fontSize: 11.5, color: muted),
          ),
          if (widget.canEdit) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => widget.onReviewTask(item),
              icon: const Icon(Icons.add_task_rounded, size: 15),
              label: Text(
                l10n.meetingReviewTask,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDockedChat({
    required AppLocalizations l10n,
    required MeetingAiState state,
    required bool isDark,
    required Color surface,
    required Color border,
    required Color text,
    required Color muted,
  }) {
    final isVi = Localizations.localeOf(context).languageCode != 'en';
    final quickPrompts = isVi
        ? const [
            'Tóm tắt các task hiện tại trên bảng này giúp tôi',
            'Tôi cần làm những việc gì tiếp theo?',
            'Đề xuất 3 việc ưu tiên nhất cho bảng này',
          ]
        : const [
            'Summarize the current tasks on this board',
            'What tasks are assigned to me next?',
            'Suggest the top 3 priority tasks for this board',
          ];

    final showThinkingRow =
        state.isChatting &&
        (state.messages.isEmpty || state.messages.last.role == 'user');

    return Column(
      children: [
        // Compact header with live board context badge + Wiki toggle + Clear
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: border)),
          ),
          child: Row(
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF232540)
                        : const Color(0xFFF3F0FF),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Color(0xFF22C55E),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          isVi
                              ? 'Ngữ cảnh bảng · Trực tiếp'
                              : 'Board context · Live',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? const Color(0xFFC4B8FF)
                                : AppColors.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: l10n.meetingResearchToggle,
                child: InkWell(
                  key: const Key('meeting-research-toggle'),
                  borderRadius: BorderRadius.circular(999),
                  onTap: state.isChatting
                      ? null
                      : () => setState(() => _research = !_research),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _research
                          ? AppColors.primaryDark.withValues(
                              alpha: isDark ? 0.35 : 0.14,
                            )
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: _research ? AppColors.primary : border,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.travel_explore_rounded,
                          size: 14,
                          color: _research
                              ? (isDark
                                    ? const Color(0xFFC4B8FF)
                                    : AppColors.primaryDark)
                              : muted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Wiki',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _research
                                ? (isDark
                                      ? const Color(0xFFC4B8FF)
                                      : AppColors.primaryDark)
                                : muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (state.messages.isNotEmpty)
                IconButton(
                  tooltip: l10n.meetingClearChat,
                  visualDensity: VisualDensity.compact,
                  onPressed: state.isChatting
                      ? null
                      : () => ref
                            .read(meetingAiProvider(widget.boardId).notifier)
                            .clearChat(),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 17,
                    color: muted,
                  ),
                ),
            ],
          ),
        ),

        // Messages area
        Expanded(
          child: state.messages.isEmpty
              ? SingleChildScrollView(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF1D1F30)
                              : const Color(0xFFF8F7FF),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.auto_awesome_rounded,
                                  size: 16,
                                  color: isDark
                                      ? const Color(0xFFC4B8FF)
                                      : AppColors.primaryDark,
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    l10n.meetingChatTitle,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: text,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              l10n.meetingChatEmpty,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: muted,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        isVi ? 'Gợi ý hỏi nhanh' : 'Quick prompts',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final prompt in quickPrompts)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: state.isChatting
                                ? null
                                : () => _sendChat(prompt),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF1F2133)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: border),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.subdirectory_arrow_right_rounded,
                                    size: 14,
                                    color: isDark
                                        ? const Color(0xFF9F8CFF)
                                        : AppColors.primaryDark,
                                  ),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: Text(
                                      prompt,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: text,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                )
              : ListView.builder(
                  controller: _chatScroll,
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  itemCount: state.messages.length + (showThinkingRow ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == state.messages.length) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: isDark
                                    ? const Color(0xFFC4B8FF)
                                    : AppColors.primaryDark,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              l10n.meetingChatThinking,
                              style: TextStyle(fontSize: 12.5, color: muted),
                            ),
                          ],
                        ),
                      );
                    }
                    final message = state.messages[index];
                    final isUser = message.role == 'user';
                    final isStreamingLast =
                        state.isChatting &&
                        !isUser &&
                        index == state.messages.length - 1;

                    return Align(
                      alignment: isUser
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 300),
                        margin: const EdgeInsets.only(bottom: 9),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: isUser
                              ? (isDark
                                    ? const Color(0xFF342E73)
                                    : const Color(0xFF5B4CF0))
                              : (isDark
                                    ? const Color(0xFF1F2133)
                                    : const Color(0xFFF4F6FA)),
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(12),
                            topRight: const Radius.circular(12),
                            bottomLeft: Radius.circular(isUser ? 12 : 4),
                            bottomRight: Radius.circular(isUser ? 4 : 12),
                          ),
                          border: isUser ? null : Border.all(color: border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (isUser)
                              Text(
                                message.content,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  height: 1.45,
                                ),
                              )
                            else
                              _buildFormattedMessage(
                                message.content,
                                textColor: text,
                                mutedColor: muted,
                                isDark: isDark,
                              ),
                            if (isStreamingLast) ...[
                              const SizedBox(height: 6),
                              SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.8,
                                  color: isDark
                                      ? const Color(0xFFC4B8FF)
                                      : AppColors.primaryDark,
                                ),
                              ),
                            ],
                            if (!isUser && message.evidence.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF171825)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(9),
                                  border: Border.all(color: border),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.verified_outlined,
                                          size: 13,
                                          color: isDark
                                              ? const Color(0xFF9F8CFF)
                                              : AppColors.primaryDark,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          isVi
                                              ? 'Dẫn chứng từ bảng'
                                              : 'Board evidence',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: isDark
                                                ? const Color(0xFFC4B8FF)
                                                : AppColors.primaryDark,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    for (final item in message.evidence)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 4,
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Icon(
                                              item.type == 'task'
                                                  ? Icons.check_circle_outline_rounded
                                                  : item.type == 'note'
                                                  ? Icons.sticky_note_2_outlined
                                                  : Icons.space_dashboard_outlined,
                                              size: 13,
                                              color: muted,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: RichText(
                                                text: TextSpan(
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    color: text,
                                                    height: 1.35,
                                                  ),
                                                  children: [
                                                    TextSpan(
                                                      text: item.label,
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                    if (item.detail.isNotEmpty)
                                                      TextSpan(
                                                        text:
                                                            ' — ${item.detail}',
                                                        style: TextStyle(
                                                          color: muted,
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                            if (!isUser && message.sources.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                l10n.meetingSources,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11.5,
                                  color: muted,
                                ),
                              ),
                              const SizedBox(height: 3),
                              for (final source in message.sources)
                                InkWell(
                                  onTap: () => _openSource(source),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 2,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.open_in_new_rounded,
                                          size: 13,
                                          color: isDark
                                              ? const Color(0xFF9F8CFF)
                                              : AppColors.primaryDark,
                                        ),
                                        const SizedBox(width: 5),
                                        Expanded(
                                          child: Text(
                                            source.title,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: isDark
                                                  ? const Color(0xFFC4B8FF)
                                                  : AppColors.primaryDark,
                                              decoration:
                                                  TextDecoration.underline,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                            if (!isUser && !isStreamingLast) ...[
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  InkWell(
                                    borderRadius: BorderRadius.circular(6),
                                    onTap: () => _copyText(
                                      _answerWithSources(message),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 3,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.copy_rounded,
                                            size: 13,
                                            color: muted,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            l10n.copy,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: muted,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (widget.canEdit &&
                                      widget.onSaveNote != null)
                                    InkWell(
                                      key: Key('meeting-save-answer-$index'),
                                      borderRadius: BorderRadius.circular(6),
                                      onTap: () => widget.onSaveNote!(
                                        _answerWithSources(message),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 3,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.sticky_note_2_outlined,
                                              size: 13,
                                              color: muted,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              l10n.meetingSaveToCanvas,
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: muted,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),

        // Input composer
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('meeting-chat-input'),
                  controller: _chat,
                  style: TextStyle(color: text, fontSize: 13.5),
                  enabled: !state.isChatting,
                  maxLength: 10000,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendChat(),
                  decoration: _inputDecoration(
                    hint: l10n.meetingChatHint,
                    isDark: isDark,
                    border: border,
                    muted: muted,
                  ).copyWith(counterText: ''),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 38,
                height: 38,
                child: IconButton(
                  key: const Key('meeting-chat-send'),
                  tooltip: l10n.meetingSend,
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.primaryDark,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.primaryDark.withValues(
                      alpha: 0.4,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: state.isChatting ? null : () => _sendChat(),
                  icon: const Icon(Icons.arrow_upward_rounded, size: 19),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFormattedMessage(
    String content, {
    required Color textColor,
    required Color mutedColor,
    required bool isDark,
  }) {
    final lines = content.replaceAll('\r\n', '\n').split('\n');
    final widgets = <Widget>[];
    final numberedRe = RegExp(r'^(\d+)\.\s+(.*)$');
    final bulletRe = RegExp(r'^[-•*]\s+(.*)$');
    final headingRe = RegExp(r'^#{1,3}\s+(.*)$');
    final accentColor = isDark ? const Color(0xFFC4B8FF) : AppColors.primaryDark;

    for (var i = 0; i < lines.length; i++) {
      final raw = lines[i].trim();
      if (raw.isEmpty) {
        if (widgets.isNotEmpty) {
          widgets.add(const SizedBox(height: 6));
        }
        continue;
      }

      final headingMatch = headingRe.firstMatch(raw);
      if (headingMatch != null) {
        widgets.add(
          Padding(
            padding: EdgeInsets.only(top: widgets.isEmpty ? 0 : 6, bottom: 3),
            child: RichText(
              text: TextSpan(
                style: TextStyle(
                  color: textColor,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
                children: _parseInlineSpans(
                  headingMatch.group(1)!,
                  textColor: textColor,
                  accentColor: accentColor,
                  isDark: isDark,
                ),
              ),
            ),
          ),
        );
        continue;
      }

      final numMatch = numberedRe.firstMatch(raw);
      if (numMatch != null) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 20,
                  height: 20,
                  margin: const EdgeInsets.only(top: 1, right: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: isDark ? 0.2 : 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    numMatch.group(1)!,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: accentColor,
                    ),
                  ),
                ),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: TextStyle(
                        color: textColor,
                        fontSize: 13,
                        height: 1.48,
                      ),
                      children: _parseInlineSpans(
                        numMatch.group(2)!,
                        textColor: textColor,
                        accentColor: accentColor,
                        isDark: isDark,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      final bulletMatch = bulletRe.firstMatch(raw);
      if (bulletMatch != null) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 5, left: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 5,
                  height: 5,
                  margin: const EdgeInsets.only(top: 7, right: 8),
                  decoration: BoxDecoration(
                    color: accentColor,
                    shape: BoxShape.circle,
                  ),
                ),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: TextStyle(
                        color: textColor,
                        fontSize: 13,
                        height: 1.48,
                      ),
                      children: _parseInlineSpans(
                        bulletMatch.group(1)!,
                        textColor: textColor,
                        accentColor: accentColor,
                        isDark: isDark,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: RichText(
            text: TextSpan(
              style: TextStyle(color: textColor, fontSize: 13, height: 1.5),
              children: _parseInlineSpans(
                raw,
                textColor: textColor,
                accentColor: accentColor,
                isDark: isDark,
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  List<InlineSpan> _parseInlineSpans(
    String text, {
    required Color textColor,
    required Color accentColor,
    required bool isDark,
  }) {
    final spans = <InlineSpan>[];
    final tokenRe = RegExp(r'(\*\*[^*]+\*\*|`[^`]+`|\[\d+\])');
    var start = 0;

    for (final match in tokenRe.allMatches(text)) {
      if (match.start > start) {
        spans.add(TextSpan(text: text.substring(start, match.start)));
      }
      final token = match.group(0)!;
      if (token.startsWith('**') && token.endsWith('**')) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: TextStyle(fontWeight: FontWeight.w700, color: textColor),
          ),
        );
      } else if (token.startsWith('`') && token.endsWith('`')) {
        spans.add(
          TextSpan(
            text: ' ${token.substring(1, token.length - 1)} ',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              backgroundColor: isDark
                  ? const Color(0xFF2B2D42)
                  : const Color(0xFFE8EBF5),
              color: accentColor,
            ),
          ),
        );
      } else {
        spans.add(
          TextSpan(
            text: token,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: accentColor,
            ),
          ),
        );
      }
      start = match.end;
    }

    if (start < text.length) {
      spans.add(TextSpan(text: text.substring(start)));
    }
    return spans;
  }
}
