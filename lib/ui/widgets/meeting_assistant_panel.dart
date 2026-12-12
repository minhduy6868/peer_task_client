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
  final bool canEdit;
  final void Function(MeetingActionItem) onReviewTask;
  final void Function(String)? onSaveNote;
  final MeetingAssistantMode mode;

  const MeetingAssistantPanel({
    super.key,
    required this.boardId,
    required this.discussionNotes,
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
          );
    } catch (error) {
      if (mounted) context.showErrorSnackBar(error);
    }
  }

  Future<void> _sendChat() async {
    final value = _chat.text.trim();
    if (value.isEmpty) return;
    _chat.clear();
    try {
      await ref
          .read(meetingAiProvider(widget.boardId).notifier)
          .sendMessage(
            content: value,
            language: Localizations.localeOf(context).languageCode == 'en'
                ? 'en'
                : 'vi',
            research: _research,
          );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_chatScroll.hasClients) {
          _chatScroll.animateTo(
            _chatScroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          );
        }
      });
    } catch (error) {
      _chat.text = value;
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
    final surface = isDark
        ? Theme.of(context).colorScheme.surface
        : AppColors.surface;
    final text = isDark
        ? Theme.of(context).colorScheme.onSurface
        : AppColors.textPrimary;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (widget.mode == MeetingAssistantMode.chat) {
          final available = constraints.maxHeight.isFinite
              ? constraints.maxHeight - 190
              : 320.0;
          return _chatSection(
            l10n,
            state,
            surface,
            text,
            chatHeight: available < 180 ? 180 : available,
          );
        }
        final sideBySide = constraints.maxWidth >= 780;
        final input = _inputSection(l10n, state, surface, text);
        final output = _planSection(l10n, state, surface, text);
        if (widget.mode == MeetingAssistantMode.planner) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [input, const SizedBox(height: 12), output],
            ),
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 36),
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
                          color: AppColors.primarySubtle,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: const Icon(
                          Icons.auto_awesome_outlined,
                          color: AppColors.primaryDark,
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
                    style: TextStyle(
                      color: isDark
                          ? text.withValues(alpha: .7)
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 24),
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
                  _chatSection(l10n, state, surface, text),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _panel({required Widget child, required Color surface}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: surface,
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(10),
    ),
    child: child,
  );

  Widget _sectionTitle(String value, Color text) => Text(
    value,
    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: text),
  );

  Widget _inputSection(
    AppLocalizations l10n,
    MeetingAiState state,
    Color surface,
    Color text,
  ) {
    return _panel(
      surface: surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(l10n.meetingInputLabel, text),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: Text(l10n.meetingIdea),
                selected: !_isTranscript,
                onSelected: (_) => setState(() => _isTranscript = false),
              ),
              ChoiceChip(
                label: Text(l10n.meetingNotesMode),
                selected: _isTranscript,
                onSelected: (_) => setState(() => _isTranscript = true),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('meeting-content-input'),
            controller: _content,
            maxLines: 8,
            minLines: 6,
            maxLength: 12000,
            decoration: InputDecoration(
              hintText: _isTranscript
                  ? l10n.meetingTranscriptHint
                  : l10n.meetingIdeaHint,
              alignLabelWithHint: true,
              border: const OutlineInputBorder(),
            ),
          ),
          if (widget.discussionNotes.isNotEmpty)
            TextButton.icon(
              onPressed: _importNotes,
              icon: const Icon(Icons.notes_rounded, size: 18),
              label: Text(l10n.meetingImportNotes),
            ),
          const SizedBox(height: 10),
          AppButton(
            key: const Key('meeting-plan-button'),
            label: state.isPlanning
                ? l10n.meetingPlanning
                : l10n.meetingPlanAction,
            icon: Icons.auto_awesome_outlined,
            isLoading: state.isPlanning,
            isFullWidth: true,
            onPressed: state.isPlanning ? null : _createPlan,
          ),
          const SizedBox(height: 10),
          Text(
            l10n.meetingSuggestionsDisclaimer,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _planSection(
    AppLocalizations l10n,
    MeetingAiState state,
    Color surface,
    Color text,
  ) {
    final plan = state.plan;
    return _panel(
      surface: surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(l10n.meetingPlanAction, text),
          if (plan != null) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 4,
              children: [
                TextButton.icon(
                  onPressed: () => _copyText(_planText(plan, l10n)),
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: Text(l10n.copy),
                ),
                if (widget.canEdit && widget.onSaveNote != null)
                  TextButton.icon(
                    key: const Key('meeting-save-plan-note'),
                    onPressed: () => widget.onSaveNote!(_planText(plan, l10n)),
                    icon: const Icon(Icons.sticky_note_2_outlined, size: 16),
                    label: Text(l10n.meetingSaveToCanvas),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          if (plan == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Column(
                  children: [
                    const Icon(
                      Icons.fact_check_outlined,
                      size: 38,
                      color: AppColors.primaryLight,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l10n.meetingPlanEmpty,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            _resultHeading(l10n.meetingSummary),
            Text(plan.summary, style: TextStyle(color: text, height: 1.5)),
            const Divider(height: 32),
            _resultHeading(l10n.meetingDecisions),
            if (plan.decisions.isEmpty)
              Text(
                l10n.meetingNoDecisions,
                style: const TextStyle(color: AppColors.textSecondary),
              )
            else
              ...plan.decisions.map(
                (decision) => Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.check_rounded,
                        size: 18,
                        color: AppColors.primaryDark,
                      ),
                      const SizedBox(width: 7),
                      Expanded(child: Text(decision)),
                    ],
                  ),
                ),
              ),
            const Divider(height: 32),
            _resultHeading(l10n.meetingActionItems),
            if (plan.actionItems.isEmpty)
              Text(
                l10n.meetingNoActions,
                style: const TextStyle(color: AppColors.textSecondary),
              )
            else
              ...plan.actionItems.map((item) => _actionItem(l10n, item)),
          ],
        ],
      ),
    );
  }

  Widget _resultHeading(String label) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: Theme.of(context).brightness == Brightness.dark
            ? AppColors.primaryLight
            : AppColors.primaryDark,
      ),
    ),
  );

  Widget _actionItem(AppLocalizations l10n, MeetingActionItem item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primarySubtle,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.title,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          if (item.description.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              item.description,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
            ),
          ],
          const SizedBox(height: 7),
          Text(
            '${l10n.meetingSuggestedOwner}: ${item.owner.isEmpty ? l10n.meetingUnknownOwner : item.owner}'
            '  ·  ${l10n.meetingDue}: ${item.dueDate.isEmpty ? l10n.meetingUnknownDue : item.dueDate}',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          if (widget.canEdit) ...[
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: () => widget.onReviewTask(item),
              icon: const Icon(Icons.add_task_rounded, size: 17),
              label: Text(l10n.meetingReviewTask),
            ),
          ],
        ],
      ),
    );
  }

  Widget _chatSection(
    AppLocalizations l10n,
    MeetingAiState state,
    Color surface,
    Color text, {
    double chatHeight = 220,
  }) {
    return _panel(
      surface: surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _sectionTitle(l10n.meetingChatTitle, text)),
              IconButton(
                key: const Key('meeting-research-toggle'),
                tooltip: l10n.meetingResearchToggle,
                onPressed: state.isChatting
                    ? null
                    : () => setState(() => _research = !_research),
                icon: Icon(
                  Icons.travel_explore_rounded,
                  size: 19,
                  color: _research ? AppColors.primaryDark : null,
                ),
              ),
              if (state.messages.isNotEmpty)
                IconButton(
                  tooltip: l10n.meetingClearChat,
                  onPressed: state.isChatting
                      ? null
                      : () => ref
                            .read(meetingAiProvider(widget.boardId).notifier)
                            .clearChat(),
                  icon: const Icon(Icons.delete_outline_rounded, size: 19),
                ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: chatHeight,
            child: state.messages.isEmpty
                ? Center(
                    child: Text(
                      l10n.meetingChatEmpty,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  )
                : ListView.builder(
                    controller: _chatScroll,
                    itemCount:
                        state.messages.length + (state.isChatting ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == state.messages.length) {
                        return Text(
                          l10n.meetingChatThinking,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                          ),
                        );
                      }
                      final message = state.messages[index];
                      final isUser = message.role == 'user';
                      return Align(
                        alignment: isUser
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 600),
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: isUser
                                ? AppColors.primarySubtle
                                : AppColors.surfaceVariant,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                message.content,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              if (!isUser && message.sources.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  l10n.meetingSources,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                for (final source in message.sources)
                                  InkWell(
                                    onTap: () => _openSource(source),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 3,
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.open_in_new_rounded,
                                            size: 14,
                                          ),
                                          const SizedBox(width: 5),
                                          Expanded(
                                            child: Text(
                                              source.title,
                                              style: const TextStyle(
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
                              if (!isUser) ...[
                                const SizedBox(height: 5),
                                Wrap(
                                  spacing: 4,
                                  children: [
                                    TextButton.icon(
                                      onPressed: () => _copyText(
                                        _answerWithSources(message),
                                      ),
                                      icon: const Icon(
                                        Icons.copy_rounded,
                                        size: 15,
                                      ),
                                      label: Text(l10n.copy),
                                    ),
                                    if (widget.canEdit &&
                                        widget.onSaveNote != null)
                                      TextButton.icon(
                                        key: Key('meeting-save-answer-$index'),
                                        onPressed: () => widget.onSaveNote!(
                                          _answerWithSources(message),
                                        ),
                                        icon: const Icon(
                                          Icons.sticky_note_2_outlined,
                                          size: 15,
                                        ),
                                        label: Text(l10n.meetingSaveToCanvas),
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
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('meeting-chat-input'),
                  controller: _chat,
                  enabled: !state.isChatting,
                  maxLength: 10000,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendChat(),
                  decoration: InputDecoration(
                    hintText: l10n.meetingChatHint,
                    counterText: '',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                key: const Key('meeting-chat-send'),
                tooltip: l10n.meetingSend,
                onPressed: state.isChatting ? null : _sendChat,
                icon: const Icon(Icons.send_rounded, size: 19),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
