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

class MeetingChatMessage {
  final String role;
  final String content;
  final List<MeetingSource> sources;

  const MeetingChatMessage(this.role, this.content, {this.sources = const []});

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

  Future<void> createPlan({
    required String text,
    required bool isTranscript,
    required String language,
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
  }) async {
    if (state.isChatting) return;
    final next = [...state.messages, MeetingChatMessage('user', content)];
    final recent = next.length > 20 ? next.sublist(next.length - 20) : next;
    while (recent.length > 1 &&
        recent.fold<int>(0, (sum, item) => sum + item.content.length) > 12000) {
      recent.removeAt(0);
    }
    state = MeetingAiState(
      plan: state.plan,
      messages: List.unmodifiable(recent),
      isChatting: true,
    );
    try {
      final reply = await _api.chatWithMeetingAssistant(
        boardId: _boardId,
        messages: recent.map((message) => message.toJson()).toList(),
        language: language,
        research: research,
      );
      final sources = [
        for (final source in reply['sources'] as List? ?? const [])
          MeetingSource.fromJson(Map<String, dynamic>.from(source as Map)),
      ];
      state = MeetingAiState(
        plan: state.plan,
        messages: List.unmodifiable([
          ...recent,
          MeetingChatMessage(
            'assistant',
            reply['reply'] as String,
            sources: sources,
          ),
        ]),
      );
    } catch (_) {
      state = MeetingAiState(
        plan: state.plan,
        messages: List.unmodifiable(recent.sublist(0, recent.length - 1)),
      );
      rethrow;
    }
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
