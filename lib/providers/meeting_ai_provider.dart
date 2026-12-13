import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/api_service.dart';
import 'app_providers.dart';

class MeetingActionItem {
  final String title;
  final String description;
  final String owner;
  final String dueDate;
  final String priority;

  const MeetingActionItem({
    required this.title,
    required this.description,
    required this.owner,
    required this.dueDate,
    required this.priority,
  });

  factory MeetingActionItem.fromJson(Map<String, dynamic> json) {
    return MeetingActionItem(
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      owner: json['owner'] as String? ?? '',
      dueDate: json['due_date'] as String? ?? '',
      priority: json['priority'] as String? ?? 'medium',
    );
  }
}

class MeetingPlan {
  final String summary;
  final List<String> decisions;
  final List<MeetingActionItem> actionItems;

  const MeetingPlan({
    required this.summary,
    required this.decisions,
    required this.actionItems,
  });

  factory MeetingPlan.fromJson(Map<String, dynamic> json) {
    return MeetingPlan(
      summary: json['summary'] as String? ?? '',
      decisions: List<String>.from(json['decisions'] as List? ?? const []),
      actionItems: [
        for (final item in json['action_items'] as List? ?? const [])
          MeetingActionItem.fromJson(Map<String, dynamic>.from(item as Map)),
      ],
    );
  }
}

class MeetingEvidence {
  final String type;
  final String label;
  final String detail;

  const MeetingEvidence({
    required this.type,
    required this.label,
    required this.detail,
  });

  factory MeetingEvidence.fromJson(Map<String, dynamic> json) =>
      MeetingEvidence(
        type: json['type'] as String? ?? 'board',
        label: json['label'] as String? ?? '',
        detail: json['detail'] as String? ?? '',
      );
}

class MeetingChatMessage {
  final String role;
  final String content;
  final List<MeetingSource> sources;
  final List<MeetingEvidence> evidence;

  const MeetingChatMessage(
    this.role,
    this.content, {
    this.sources = const [],
    this.evidence = const [],
  });

  Map<String, String> toJson() => {'role': role, 'content': content};
}

class MeetingSource {
  final String title;
  final String url;
  final String extract;

  const MeetingSource({
    required this.title,
    required this.url,
    required this.extract,
  });

  factory MeetingSource.fromJson(Map<String, dynamic> json) => MeetingSource(
    title: json['title'] as String? ?? '',
    url: json['url'] as String? ?? '',
    extract: json['extract'] as String? ?? '',
  );
}

class MeetingAiState {
  final MeetingPlan? plan;
  final List<MeetingChatMessage> messages;
  final bool isPlanning;
  final bool isChatting;

  const MeetingAiState({
    this.plan,
    this.messages = const [],
    this.isPlanning = false,
    this.isChatting = false,
  });
}

class MeetingAiNotifier extends StateNotifier<MeetingAiState> {
  final ApiService _api;
  final String _boardId;

  MeetingAiNotifier(this._api, this._boardId) : super(const MeetingAiState());

  Map<String, dynamic>? _buildContext({
    List<Map<String, dynamic>>? discussionNotes,
    List<String>? onlineMembers,
  }) {
    final map = <String, dynamic>{};
    if (discussionNotes != null && discussionNotes.isNotEmpty) {
      map['discussion_notes'] = discussionNotes
          .take(12)
          .map(
            (n) => {
              'authorName': (n['authorName'] ?? '').toString(),
              'text': (n['text'] ?? '').toString(),
            },
          )
          .toList();
    }
    if (onlineMembers != null && onlineMembers.isNotEmpty) {
      map['online_members'] = onlineMembers.take(10).toList();
    }
    if (state.plan != null) {
      map['current_plan'] = {'summary': state.plan!.summary};
    }
    return map.isEmpty ? null : map;
  }

  Future<void> createPlan({
    required String text,
    required bool isTranscript,
    required String language,
    List<Map<String, dynamic>>? discussionNotes,
    List<String>? onlineMembers,
  }) async {
    if (state.isPlanning) return;
    state = MeetingAiState(
      plan: state.plan,
      messages: state.messages,
      isPlanning: true,
    );
    try {
      final result = await _api.createMeetingPlan(
        boardId: _boardId,
        text: text,
        isTranscript: isTranscript,
        language: language,
        context: _buildContext(
          discussionNotes: discussionNotes,
          onlineMembers: onlineMembers,
        ),
      );
      state = MeetingAiState(
        plan: MeetingPlan.fromJson(result),
        messages: state.messages,
      );
    } catch (_) {
      state = MeetingAiState(plan: state.plan, messages: state.messages);
      rethrow;
    }
  }

  Future<void> sendMessage({
    required String content,
    required String language,
    bool research = false,
    List<Map<String, dynamic>>? discussionNotes,
    List<String>? onlineMembers,
  }) async {
    if (state.isChatting) return;
    final next = [...state.messages, MeetingChatMessage('user', content)];
    final recent = next.length > 20 ? next.sublist(next.length - 20) : next;
    while (recent.length > 1 &&
        recent.fold<int>(0, (sum, item) => sum + item.content.length) > 12000) {
      recent.removeAt(0);
    }
    final payloadMessages = recent.map((message) => message.toJson()).toList();
    final ctx = _buildContext(
      discussionNotes: discussionNotes,
      onlineMembers: onlineMembers,
    );

    state = MeetingAiState(
      plan: state.plan,
      messages: List.unmodifiable(recent),
      isChatting: true,
    );

    var streamedText = '';
    var streamedSources = <MeetingSource>[];
    var streamedEvidence = <MeetingEvidence>[];
    var gotAnyEvent = false;

    try {
      await for (final event in _api.streamMeetingAssistant(
        boardId: _boardId,
        messages: payloadMessages,
        language: language,
        research: research,
        context: ctx,
      )) {
        final type = event['type'] as String?;
        if (type == 'evidence') {
          gotAnyEvent = true;
          streamedEvidence = [
            for (final item in event['evidence'] as List? ?? const [])
              MeetingEvidence.fromJson(Map<String, dynamic>.from(item as Map)),
          ];
        } else if (type == 'sources') {
          gotAnyEvent = true;
          streamedSources = [
            for (final source in event['sources'] as List? ?? const [])
              MeetingSource.fromJson(Map<String, dynamic>.from(source as Map)),
          ];
        } else if (type == 'delta') {
          gotAnyEvent = true;
          final delta = event['content'] as String? ?? '';
          if (delta.isNotEmpty) {
            streamedText += delta;
            state = MeetingAiState(
              plan: state.plan,
              messages: List.unmodifiable([
                ...recent,
                MeetingChatMessage(
                  'assistant',
                  streamedText,
                  sources: streamedSources,
                  evidence: streamedEvidence,
                ),
              ]),
              isChatting: true,
            );
          }
        } else if (type == 'done') {
          gotAnyEvent = true;
          final finalReply = (event['reply'] as String?) ?? streamedText;
          if (event['sources'] is List) {
            streamedSources = [
              for (final source in event['sources'] as List)
                MeetingSource.fromJson(
                  Map<String, dynamic>.from(source as Map),
                ),
            ];
          }
          if (event['evidence'] is List) {
            streamedEvidence = [
              for (final item in event['evidence'] as List)
                MeetingEvidence.fromJson(
                  Map<String, dynamic>.from(item as Map),
                ),
            ];
          }
          state = MeetingAiState(
            plan: state.plan,
            messages: List.unmodifiable([
              ...recent,
              MeetingChatMessage(
                'assistant',
                finalReply,
                sources: streamedSources,
                evidence: streamedEvidence,
              ),
            ]),
          );
          return;
        } else if (type == 'error') {
          throw StateError(
            (event['message'] as String?) ?? 'Meeting AI is unavailable',
          );
        }
      }

      if (gotAnyEvent && streamedText.trim().isNotEmpty) {
        state = MeetingAiState(
          plan: state.plan,
          messages: List.unmodifiable([
            ...recent,
            MeetingChatMessage(
              'assistant',
              streamedText,
              sources: streamedSources,
              evidence: streamedEvidence,
            ),
          ]),
        );
        return;
      }

      // Fallback to standard JSON endpoint if stream ended without events
      await _fallbackChat(
        recent: recent,
        payloadMessages: payloadMessages,
        language: language,
        research: research,
        context: ctx,
      );
    } catch (_) {
      if (!gotAnyEvent) {
        try {
          await _fallbackChat(
            recent: recent,
            payloadMessages: payloadMessages,
            language: language,
            research: research,
            context: ctx,
          );
          return;
        } catch (_) {
          state = MeetingAiState(
            plan: state.plan,
            messages: List.unmodifiable(recent.sublist(0, recent.length - 1)),
          );
          rethrow;
        }
      }
      state = MeetingAiState(
        plan: state.plan,
        messages: streamedText.trim().isNotEmpty
            ? List.unmodifiable([
                ...recent,
                MeetingChatMessage(
                  'assistant',
                  streamedText,
                  sources: streamedSources,
                ),
              ])
            : List.unmodifiable(recent.sublist(0, recent.length - 1)),
      );
      if (streamedText.trim().isEmpty) rethrow;
    }
  }

  Future<void> _fallbackChat({
    required List<MeetingChatMessage> recent,
    required List<Map<String, String>> payloadMessages,
    required String language,
    required bool research,
    required Map<String, dynamic>? context,
  }) async {
    final reply = await _api.chatWithMeetingAssistant(
      boardId: _boardId,
      messages: payloadMessages,
      language: language,
      research: research,
      context: context,
    );
    final sources = [
      for (final source in reply['sources'] as List? ?? const [])
        MeetingSource.fromJson(Map<String, dynamic>.from(source as Map)),
    ];
    final evidence = [
      for (final item in reply['evidence'] as List? ?? const [])
        MeetingEvidence.fromJson(Map<String, dynamic>.from(item as Map)),
    ];
    state = MeetingAiState(
      plan: state.plan,
      messages: List.unmodifiable([
        ...recent,
        MeetingChatMessage(
          'assistant',
          reply['reply'] as String,
          sources: sources,
          evidence: evidence,
        ),
      ]),
    );
  }

  void clearChat() {
    state = MeetingAiState(plan: state.plan);
  }
}

final meetingAiProvider =
    StateNotifierProvider.family<MeetingAiNotifier, MeetingAiState, String>((
      ref,
      boardId,
    ) {
      return MeetingAiNotifier(ref.watch(apiServiceProvider), boardId);
    });
