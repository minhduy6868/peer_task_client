import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peertask/l10n/app_localizations.dart';
import 'package:peertask/models/board/board.dart';
import 'package:peertask/models/user/user.dart';
import 'package:peertask/providers/app_providers.dart';
import 'package:peertask/providers/language_provider.dart';
import 'package:peertask/services/api_service.dart';
import 'package:peertask/services/storage_service.dart';
import 'package:peertask/ui/screens/board_screen.dart';
import 'package:peertask/ui/theme/app_theme.dart';

import 'package:peertask/models/operation/operation.dart';

class _FakeStorageService extends Fake implements StorageService {
  @override
  Future<void> saveLastWorkspace(String? workspaceId) async {}
  @override
  String? getLastWorkspace() => 'ws-1';
  @override
  String? getAuthToken() => 'dummy-token';
  @override
  Map<String, dynamic>? getUser() => {
    'id': 'user-1',
    'email': 'dev@peertask.com',
    'name': 'Alex Developer',
  };
  @override
  Future<void> saveUser(Map<String, dynamic> user) async {}
  @override
  Map<String, dynamic>? getBoardDraft(String boardId) => null;
  @override
  Future<void> saveBoardDraft(
    String boardId,
    Map<String, dynamic> draft,
  ) async {}
  @override
  Future<void> clearBoardDraft(String boardId) async {}
  @override
  List<Operation> getPendingOperations(String boardId) => const [];
  @override
  Future<void> clearPendingOperation(String boardId, String opId) async {}
}

class _FakeApiService extends Fake implements ApiService {
  @override
  String? get accessToken => 'dummy-token';

  @override
  String? get refreshToken => null;

  @override
  Future<void> loadTokens() async {}

  @override
  Future<void> clearTokens() async {}

  @override
  Future<void> saveOperation({
    required String boardId,
    required String operationId,
    required String operationType,
    required Map<String, dynamic> payload,
    required int timestamp,
  }) async {}

  @override
  Future<Board> getBoard(String boardId) async {
    return const Board(
      id: 'board-1',
      workspaceId: 'ws-1',
      name: 'Mobile App Tasks',
      description: 'Sprint 24 Kanban',
      permission: 'edit',
    );
  }

  @override
  Future<Map<String, dynamic>> createMeetingPlan({
    required String boardId,
    required String text,
    required bool isTranscript,
    required String language,
  }) async => {
    'summary': 'Prepare a demo for the team.',
    'decisions': ['Build the main flow'],
    'action_items': [],
  };

  @override
  Future<Map<String, dynamic>> chatWithMeetingAssistant({
    required String boardId,
    required List<Map<String, String>> messages,
    required String language,
    bool research = false,
  }) async => {'reply': 'Start with the main flow.'};

  @override
  Future<List<Map<String, dynamic>>> getBoardOperations(
    String boardId, {
    int? since,
  }) async => [];

  @override
  Future<List<Map<String, dynamic>>> getWorkspaceMembers(
    String workspaceId,
  ) async {
    return [
      {
        'user_id': 'user-1',
        'name': 'Alex Dev',
        'email': 'dev@peertask.com',
        'role': 'owner',
      },
      {
        'user_id': 'user-2',
        'name': 'Sarah UX',
        'email': 'sarah@peertask.com',
        'role': 'editor',
      },
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> getBoardMembers(String boardId) async {
    return [
      {
        'user_id': 'user-1',
        'name': 'Alex Dev',
        'email': 'dev@peertask.com',
        'permission': 'owner',
      },
      {
        'user_id': 'user-2',
        'name': 'Sarah UX',
        'email': 'sarah@peertask.com',
        'permission': 'editor',
      },
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> getBoardTasks(
    String boardId, {
    String? assigneeId,
    String? status,
    String? priority,
    String? parentId,
  }) async {
    return [
      {
        'id': 'task-1',
        'title': 'Customer Journey Mapping',
        'description': 'Mapping out UX flows and friction points',
        'status': 'todo',
        'priority': 'medium',
        'labels': ['Design'],
        'assignees': ['user-1', 'user-2'],
        'deadline': '2026-10-25T12:00:00Z',
      },
      {
        'id': 'task-2',
        'title': 'Database Customization',
        'description': 'Configuring PostgreSQL tables and indexing',
        'status': 'doing',
        'priority': 'high',
        'labels': ['Development'],
        'assignees': ['user-1'],
        'deadline': '2026-10-21T12:00:00Z',
      },
      {
        'id': 'task-3',
        'title': 'Redesign Marketing Website',
        'description': 'Polish hero and CTA sections',
        'status': 'done',
        'priority': 'low',
        'labels': ['Marketing'],
        'assignees': ['user-2'],
        'deadline': '2026-10-17T12:00:00Z',
      },
    ];
  }
}

class _FakeLanguageNotifier extends StateNotifier<Locale>
    implements LanguageNotifier {
  _FakeLanguageNotifier(super.initial);

  @override
  Future<void> setLanguage(String code) async {
    state = Locale(code);
  }

  @override
  void toggleLanguage() {
    state = Locale(state.languageCode == 'en' ? 'vi' : 'en');
  }
}

class _MockAuthNotifier extends AuthNotifier {
  _MockAuthNotifier(super.ref) {
    state = AuthState(
      user: const User(
        id: 'user-1',
        email: 'dev@peertask.com',
        name: 'Alex Developer',
        avatar: null,
      ),
      accessToken: 'dummy-token',
    );
  }
}

Widget _buildTestApp({
  required Widget child,
  Size size = const Size(1280, 800),
}) {
  final fakeApi = _FakeApiService();
  final fakeStorage = _FakeStorageService();

  return ProviderScope(
    overrides: [
      apiServiceProvider.overrideWithValue(fakeApi),
      storageServiceProvider.overrideWithValue(fakeStorage),
      currentBoardIdProvider.overrideWith((ref) => 'board-1'),
      languageProvider.overrideWith(
        (ref) => _FakeLanguageNotifier(const Locale('vi')),
      ),
      authStateProvider.overrideWith((ref) => _MockAuthNotifier(ref)),
      currentBoardProvider.overrideWith(
        (ref) async => const Board(
          id: 'board-1',
          workspaceId: 'ws-1',
          name: 'Mobile App Tasks',
          permission: 'edit',
        ),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('vi'),
      home: MediaQuery(
        data: MediaQueryData(size: size),
        child: child,
      ),
    ),
  );
}

void main() {
  testWidgets(
    'BoardScreen renders Organix-style header, tabs, pastel column banners and task cards',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        _buildTestApp(child: const BoardScreen(boardId: 'board-1')),
      );
      await tester.pumpAndSettle();

      // Verify Board Title & Add Task button
      expect(find.text('Mobile App Tasks'), findsOneWidget);
      expect(find.byIcon(Icons.add_rounded), findsWidgets);

      // Back to the board list, and Board / Canvas switches in the sidebar
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
      expect(find.byIcon(Icons.view_kanban_outlined), findsWidgets);
      expect(find.byIcon(Icons.draw_outlined), findsOneWidget);
      expect(find.byIcon(Icons.auto_awesome_outlined), findsWidgets);

      // One search box and the light/dark switch in the top bar
      expect(find.byIcon(Icons.search_rounded), findsOneWidget);
      expect(find.byIcon(Icons.dark_mode_outlined), findsOneWidget);

      // Four columns: To do, Doing, Review, Done
      expect(find.text('CẦN LÀM'), findsWidgets);
      expect(find.text('ĐANG LÀM'), findsWidgets);
      expect(find.text('REVIEW / KIỂM THỬ'), findsWidgets);
      expect(find.text('ĐÃ HOÀN THÀNH'), findsWidgets);

      // Verify task cards loaded from board
      expect(find.text('Customer Journey Mapping'), findsOneWidget);
      expect(find.text('Database Customization'), findsOneWidget);
      expect(find.text('Redesign Marketing Website'), findsOneWidget);

      // Task labels
      expect(find.text('Design'), findsOneWidget);
      expect(find.text('Development'), findsOneWidget);
      expect(find.text('Marketing'), findsOneWidget);

      await tester.tap(find.byKey(const Key('board-nav-meeting')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('meeting-planner-note')), findsOneWidget);
      expect(find.byKey(const Key('meeting-content-input')), findsOneWidget);
      expect(find.byKey(const Key('meeting-chat-input')), findsOneWidget);
      await tester.tap(find.byKey(const Key('board-members-tab')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('meeting-chat-input')), findsNothing);
      await tester.tap(find.byKey(const Key('board-ai-chat-tab')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('meeting-chat-input')), findsOneWidget);
    },
  );

  testWidgets(
    'BoardScreen adapts responsively on phone viewport without layout overflow',
    (tester) async {
      // Typical mobile screen: 390 x 844 (iPhone 14 / modern Android)
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        _buildTestApp(
          size: const Size(390, 844),
          child: const BoardScreen(boardId: 'board-1'),
        ),
      );
      await tester.pumpAndSettle();

      // Must not throw any RenderFlex overflow exception
      expect(tester.takeException(), isNull);

      // Search box is visible on mobile
      expect(find.byIcon(Icons.search_rounded), findsOneWidget);
      expect(find.byType(TextField), findsWidgets);

      // Menu opens the sidebar drawer
      await tester.tap(find.byIcon(Icons.menu_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(Drawer), findsOneWidget);
      await tester.tap(find.byKey(const Key('board-nav-meeting')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('meeting-planner-note')), findsOneWidget);
      expect(find.byKey(const Key('meeting-content-input')), findsOneWidget);
      expect(find.byKey(const Key('meeting-chat-input')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AI plan and chat answer are reviewed before becoming canvas notes',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        _buildTestApp(child: const BoardScreen(boardId: 'board-1')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('board-nav-meeting')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('meeting-content-input')),
        'Prepare our demo',
      );
      final planButton = find.byKey(const Key('meeting-plan-button'));
      await tester.ensureVisible(planButton);
      await tester.tap(planButton);
      await tester.pumpAndSettle();
      final savePlan = find.byKey(const Key('meeting-save-plan-note'));
      await tester.ensureVisible(savePlan);
      await tester.tap(savePlan);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('meeting-note-review-input')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('meeting-note-confirm')));
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is SelectableText &&
              widget.data?.contains('Prepare a demo for the team.') == true,
        ),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const Key('meeting-chat-input')),
        'Next step?',
      );
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();
      final saveAnswer = find.byKey(const Key('meeting-save-answer-1'));
      await tester.ensureVisible(saveAnswer);
      await tester.tap(saveAnswer);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('meeting-note-review-input')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('meeting-note-confirm')));
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is SelectableText &&
              widget.data == 'Start with the main flow.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
