import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:math_world/src/core/services/storage_service.dart';
import 'package:math_world/src/core/services/graphics_settings.dart';
import 'package:math_world/src/features/leveled_practice/screens/practice_screen.dart';
import 'package:math_world/src/features/profile/screens/mistake_review_screen.dart';
import 'package:math_world/src/features/profile/screens/student_status_screen.dart';
import 'package:math_world/src/features/profile/screens/sync_data_screen.dart';
import 'package:math_world/src/features/profile/screens/profile_screen.dart';
import 'package:math_world/src/features/achievements/screens/achievements_screen.dart';
import 'package:math_world/src/shared/models/question.dart';
import 'package:math_world/src/shared/models/student_progress.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:math_world/src/shared/widgets/game_button.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final store = LearningStore.instance;

  setUpAll(() async {
    GraphicsSettings.quality.value = 'Low';
    SharedPreferences.setMockInitialValues({
      'soundEffects': false,
      'voiceEnabled': false,
    });
    await store.initialize();
    await store.switchLearner('profile-test');
    await store.saveStudentProfile(name: 'Ana Cruz', gender: 'girl');
    const question = Question(6, 7);
    await store.record(
      Attempt(
        question: question,
        given: question.answer,
        seconds: 2,
        mode: 'practice',
        session: 'session-one',
        date: DateTime(2026, 11, 2, 10),
      ),
    );
    await store.record(
      Attempt(
        question: question,
        given: 40,
        seconds: 3,
        mode: 'practice',
        session: 'session-one',
        date: DateTime(2026, 11, 2, 10, 1),
      ),
    );
  });

  testWidgets('profile header shows the student name instead of device ID', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Ana Cruz'), findsOneWidget);
    expect(find.text('profile-test'), findsNothing);
  });

  testWidgets('status shows calculated student progress', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: StudentStatusScreen()));
    await tester.pumpAndSettle();
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('1 correct  •  1 to review'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Level 1 of 4'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Level 1 of 4'), findsOneWidget);
  });

  testWidgets('achievements use the game reward HUD on a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: AchievementsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('MY ACHIEVEMENTS'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('REWARD COLLECTION'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('REWARD COLLECTION'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('FIRST STEPS'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('FIRST STEPS'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mistake review groups session and launches exact questions', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: MistakeReviewScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Your answer: 40'), findsOneWidget);
    expect(find.text('Correct: 42'), findsOneWidget);
    final practiceButton = find.byWidgetPredicate(
      (widget) =>
          widget is GameMenuButton && widget.title == 'Practice this session',
    );
    await tester.ensureVisible(practiceButton);
    await tester.pumpAndSettle();
    await tester.tap(practiceButton);
    await tester.pumpAndSettle();
    final practice = tester.widget<PracticeScreen>(find.byType(PracticeScreen));
    expect(practice.mode, 'review');
    expect(practice.reviewQuestions.single.answer, 42);
  });

  testWidgets('sync screen keeps data local without configuration', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SyncDataScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Saved on this device'), findsOneWidget);
    final syncButton = find.byWidgetPredicate(
      (widget) => widget is GameMenuButton && widget.title == 'Sync now',
    );
    await tester.scrollUntilVisible(syncButton, 250);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(syncButton);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    final message = find.text(
      'Saved locally. Cloud sync will activate after Supabase is configured.',
    );
    await tester.scrollUntilVisible(message, 250);
    expect(message, findsOneWidget);
  });
}
