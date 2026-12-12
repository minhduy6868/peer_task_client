import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peertask/providers/app_providers.dart';
import 'package:peertask/providers/meeting_ai_provider.dart';
import 'package:peertask/services/api_service.dart';

class _FakeAiApi extends Fake implements ApiService {
  String? requestedBoard;
  bool? requestedTranscript;
  List<Map<String, String>>? sentMessages;
  bool requestedResearch = false;

  @override
  Future<Map<String, dynamic>> createMeetingPlan({
    required String boardId,
    required String text,
    required bool isTranscript,
    required String language,
    Map<String, dynamic>? context,
  }) async {
    requestedBoard = boardId;
    requestedTranscript = isTranscript;
    return {
      'summary': 'The team agreed on a demo.',
      'decisions': ['Build a demo'],
      'action_items': [
        {
          'title': 'Prepare demo',
          'description': 'Show the main flow',
          'owner': 'Lan',
          'due_date': '',
          'priority': 'high',
        },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> chatWithMeetingAssistant({
    required String boardId,
    required List<Map<String, String>> messages,
    required String language,
    bool research = false,
    Map<String, dynamic>? context,
  }) async {
    requestedBoard = boardId;
    sentMessages = messages;
    requestedResearch = research;
    return {
      'reply': 'Start with a small demo.',
      if (research)
        'sources': [
          {
            'title': 'Project management',
            'url': 'https://en.wikipedia.org/?curid=24031',
            'extract': 'Planning work.',
          },
        ],
    };
  }
}

void main() {
  test('plans and chats in the selected board through ApiService', () async {
    final api = _FakeAiApi();
    final container = ProviderContainer(
      overrides: [apiServiceProvider.overrideWithValue(api)],
    );
    addTearDown(container.dispose);

    const boardId = '24a360ad-fbcd-4da7-ba7b-015b5459eed7';
    final notifier = container.read(meetingAiProvider(boardId).notifier);
    await notifier.createPlan(
      text: 'We agreed to build a demo.',
      isTranscript: true,
      language: 'en',
    );

    final plan = container.read(meetingAiProvider(boardId)).plan!;
    expect(api.requestedBoard, boardId);
    expect(api.requestedTranscript, isTrue);
    expect(plan.decisions, ['Build a demo']);
    expect(plan.actionItems.single.owner, 'Lan');

    await notifier.sendMessage(content: 'What next?', language: 'en');
    final messages = container.read(meetingAiProvider(boardId)).messages;
    expect(api.sentMessages!.single, {'role': 'user', 'content': 'What next?'});
    expect(messages.map((message) => message.role), ['user', 'assistant']);
    expect(messages.last.content, 'Start with a small demo.');

    await notifier.sendMessage(
      content: 'Find a source',
      language: 'en',
      research: true,
    );
    expect(api.requestedResearch, isTrue);
    expect(
      container
          .read(meetingAiProvider(boardId))
          .messages
          .last
          .sources
          .single
          .title,
      'Project management',
    );
  });
}
