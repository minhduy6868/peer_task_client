import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peertask/l10n/app_localizations.dart';
import 'package:peertask/providers/app_providers.dart';
import 'package:peertask/providers/meeting_ai_provider.dart';
import 'package:peertask/services/api_service.dart';
import 'package:peertask/ui/widgets/meeting_assistant_panel.dart';

class _FakeAiApi extends Fake implements ApiService {
  String? planBoard;
  bool? transcript;

  @override
  Future<Map<String, dynamic>> createMeetingPlan({
    required String boardId,
    required String text,
    required bool isTranscript,
    required String language,
    Map<String, dynamic>? context,
  }) async {
    planBoard = boardId;
    transcript = isTranscript;
    return {
      'summary': 'The team will prepare a demo.',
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
  }) async => {
    'reply': 'Start with the demo.',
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

void main() {
  testWidgets(
    'Meeting assistant uses board notes and reviews suggested tasks',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      final api = _FakeAiApi();
      MeetingActionItem? reviewed;
      String? savedNote;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiServiceProvider.overrideWithValue(api)],
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: MeetingAssistantPanel(
                boardId: 'board-1',
                discussionNotes: const [
                  {'authorName': 'Lan', 'text': 'We agreed to build a demo.'},
                ],
                canEdit: true,
                onReviewTask: (item) => reviewed = item,
                onSaveNote: (text) => savedNote = text,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Use discussion notes from this board'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Lan: We agreed to build a demo.'),
        findsOneWidget,
      );

      await tester.ensureVisible(find.byKey(const Key('meeting-plan-button')));
      await tester.tap(find.byKey(const Key('meeting-plan-button')));
      await tester.pumpAndSettle();
      expect(api.planBoard, 'board-1');
      expect(api.transcript, isTrue);
      expect(find.text('The team will prepare a demo.'), findsOneWidget);

      final review = find.text('Review and create task');
      await tester.ensureVisible(review);
      await tester.tap(review);
      expect(reviewed?.title, 'Prepare demo');

      final savePlan = find.byKey(const Key('meeting-save-plan-note'));
      await tester.ensureVisible(savePlan);
      await tester.tap(savePlan);
      expect(savedNote, contains('The team will prepare a demo.'));

      await tester.ensureVisible(find.byKey(const Key('meeting-chat-input')));
      await tester.enterText(
        find.byKey(const Key('meeting-chat-input')),
        'How should we start?',
      );
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();
      final saveAnswer = find.byKey(const Key('meeting-save-answer-1'));
      await tester.ensureVisible(saveAnswer);
      await tester.tap(saveAnswer);
      expect(savedNote, 'Start with the demo.');
      await tester.ensureVisible(
        find.byKey(const Key('meeting-research-toggle')),
      );
      await tester.tap(find.byKey(const Key('meeting-research-toggle')));
      await tester.enterText(
        find.byKey(const Key('meeting-chat-input')),
        'Find a source for this plan',
      );
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();
      expect(find.text('Project management'), findsOneWidget);
      final sourcedAnswer = find.byKey(const Key('meeting-save-answer-3'));
      await tester.ensureVisible(sourcedAnswer);
      await tester.tap(sourcedAnswer);
      expect(savedNote, contains('https://en.wikipedia.org/?curid=24031'));
      expect(tester.takeException(), isNull);
    },
  );
}
