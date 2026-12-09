import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:math_world/src/core/services/storage_service.dart';
import 'package:math_world/src/features/game_selection/models/session_curriculum.dart';
import 'package:math_world/src/features/game_selection/screens/session_assessment_screen.dart';
import 'package:math_world/src/features/game_selection/screens/session_activity_screen.dart';
import 'package:math_world/src/features/game_selection/screens/session_menu_screen.dart';
import 'package:math_world/src/features/game_selection/screens/session_workshop_screen.dart';
import 'package:math_world/src/features/game_selection/screens/session_widgets.dart';
import 'package:math_world/src/shared/widgets/game_button.dart';
import 'package:math_world/src/shared/widgets/moving_background.dart';
import 'package:math_world/src/shared/widgets/sculpted_math.dart';

import 'helpers/progress_test_helpers.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({'soundEffects': false});
    await LearningStore.instance.initialize();
  });
  setUp(() {
    LearningStore.instance.sessionDrafts.clear();
    LearningStore.instance.sessionProgress.clear();
  });

  test('revised banks stay accurate and within the product limit', () {
    for (var s = 1; s <= 8; s++) {
      final items = SessionCurriculum.play(s);
      expect(
        items.length,
        s == 4
            ? 5
            : s >= 7
            ? 20
            : 10,
      );
      for (final item in items) {
        expect(item.a! * item.b!, lessThanOrEqualTo(1000000));
        if (item.masked == null) {
          expect(item.answer, item.a! * item.b!);
        } else {
          expect(item.masked!.replaceFirst('_', '${item.answer}'), '${item.a}');
        }
      }
      expect(SessionCurriculum.diagnostic(s), hasLength(5));
    }
    for (final level in ['easy', 'average', 'hard']) {
      expect(SessionCurriculum.group(level), hasLength(20));
    }
    expect(SessionCurriculum.play(5).last.answer, 59451);
    expect(SessionCurriculum.group('hard').last.answer, 55216);
    expect(SessionCurriculum.play(6)[2].b, 20);
  });

  test('progress cannot skip sectors and is isolated by learner', () async {
    final store = LearningStore.instance;
    await store.switchLearner('curriculum-test');
    await store.completeSessionActivity(1, 3);
    expect(store.sessionProgressFor(1), 0);
    await store.completeSessionActivity(1, 1);
    await store.completeSessionActivity(1, 2);
    expect(store.sessionProgressFor(1), 2);
    expect(store.sessionProgressFor(2), 0);
    await store.switchLearner('other-curriculum');
    expect(store.sessionProgressFor(1), 0);
    await store.switchLearner('curriculum-test');
    expect(store.sessionProgressFor(1), 2);
  });

  testWidgets(
    'diagnostic requires submission and language changes preserve selection',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: SessionAssessmentScreen(sessionNumber: 1, diagnostic: true),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      final answer = tester
          .widget<ProductDisplay>(find.byType(ProductDisplay))
          .item
          .answer;
      final choice = find.byKey(ValueKey('answer-choice-$answer'));
      await tester.ensureVisible(choice);
      await tester.pump();
      await tester.tap(choice);
      await tester.pump();
      expect(find.text('Correct! Well done.'), findsNothing);
      await tester.tap(find.byType(DropdownButton<LessonLanguage>));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Filipino').last);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.widget<AnswerChoiceTile>(choice).selected, isTrue);
      expect(find.text('TABLE'), findsNothing);
      await tester.ensureVisible(find.text('ISUMITE'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('ISUMITE'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Tama! Magaling.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await flushProgressWrites(tester);
    },
  );

  testWidgets('hinted correct answers earn ten points only after submission', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: SessionAssessmentScreen(sessionNumber: 1)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final answer = tester
        .widget<ProductDisplay>(find.byType(ProductDisplay))
        .item
        .answer;
    await tester.ensureVisible(find.text('HINT'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('HINT'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('BACK'), findsOneWidget);
    await tester.tap(find.text('BACK'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.ensureVisible(find.byKey(ValueKey('answer-choice-$answer')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(ValueKey('answer-choice-$answer')));
    await tester.pump();
    expect(find.text('Item 1 of 10 • 0 points'), findsOneWidget);
    await tester.ensureVisible(find.text('SUBMIT ANSWER'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('SUBMIT ANSWER'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Item 1 of 10 • 10 points'), findsOneWidget);
    expect(find.text('SUBMIT ANSWER'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await flushProgressWrites(tester);
  });

  testWidgets('all session labs render on a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (var s = 1; s <= 8; s++) {
      await tester.pumpWidget(
        MaterialApp(
          home: SessionWorkshopScreen(
            key: ValueKey(s),
            sessionNumber: s,
            activity: SessionActivity.simulate,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull, reason: 'Session $s');
      expect(
        find.text('TABLE'),
        findsNothing,
        reason: 'Table tool must only appear in Learn activities',
      );
    }
    await tester.pumpWidget(const SizedBox());
    await flushProgressWrites(tester);
  });

  testWidgets('shared session pause and table HUDs open and close', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SessionWorkshopScreen(
          sessionNumber: 1,
          activity: SessionActivity.learn,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(MovingBackground), findsOneWidget);
    expect(
      tester
          .widget<SessionReferenceButton>(
            find.widgetWithText(SessionReferenceButton, 'MENU'),
          )
          .color,
      const Color(0xFFFFC552),
    );
    await tester.tap(find.text('MENU'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('PAUSE'), findsOneWidget);
    expect(find.text('BACK TO SESSION'), findsOneWidget);
    expect(find.text('CONTINUE'), findsOneWidget);
    await tester.ensureVisible(find.text('CONTINUE'));
    await tester.tap(find.text('CONTINUE'));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.ensureVisible(find.text('TABLE'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('TABLE'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('1 × 1'), findsOneWidget);
    expect(find.text('1 × 12'), findsOneWidget);
    final tableTwo = find.byWidgetPredicate(
      (widget) =>
          widget is SessionReferenceButton &&
          widget.label == '2' &&
          widget.onPressed != null,
    );
    await tester.tap(tableTwo);
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      tester.widget<SessionReferenceButton>(tableTwo).color,
      const Color(0xFF52D39A),
    );
    final tableBack = find.widgetWithText(SessionReferenceButton, 'BACK');
    await tester.ensureVisible(tableBack);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(tableBack);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('1 × 1'), findsNothing);
    await tester.tap(find.text('TABLE'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      tester.widget<SessionReferenceButton>(tableTwo).color,
      const Color(0xFF52D39A),
    );
    await tester.ensureVisible(tableBack);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(tableBack);
    await tester.pumpWidget(const SizedBox());
    await flushProgressWrites(tester);
  });

  testWidgets('pause exit returns to the containing session screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const SessionWorkshopScreen(
                    sessionNumber: 1,
                    activity: SessionActivity.learn,
                  ),
                ),
              ),
              child: const Text('SESSION SCREEN'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('SESSION SCREEN'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SessionWorkshopScreen), findsOneWidget);
    await tester.tap(find.text('MENU'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('BACK TO SESSION'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('SESSION SCREEN'), findsOneWidget);
    expect(find.byType(SessionWorkshopScreen), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await flushProgressWrites(tester);
  });

  testWidgets('session menu reflects earned progress', (tester) async {
    LearningStore.instance.sessionProgress[1] = 1;
    await tester.pumpWidget(
      const MaterialApp(home: SessionMenuScreen(sessionNumber: 1)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('BACK'), findsOneWidget);
    expect(find.text('MENU'), findsNothing);
    expect(find.text('PROGRESS • 1 of 5 completed'), findsOneWidget);
    expect(
      tester
          .widget<GameMenuButton>(find.widgetWithText(GameMenuButton, 'LEARN'))
          .icon,
      Icons.school_rounded,
    );
    expect(
      tester
          .widget<GameMenuButton>(
            find.widgetWithText(GameMenuButton, 'EXPLORE'),
          )
          .icon,
      Icons.lock_rounded,
    );
    await tester.pumpWidget(const SizedBox());
    await flushProgressWrites(tester);
  });

  testWidgets('all game layouts fit a small phone in each language', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (var s = 1; s <= 8; s++) {
      await tester.pumpWidget(
        MaterialApp(
          home: SessionAssessmentScreen(key: ValueKey(s), sessionNumber: s),
        ),
      );
      for (final language in LessonLanguage.values) {
        tester
            .widget<DropdownButton<LessonLanguage>>(
              find.byType(DropdownButton<LessonLanguage>),
            )
            .onChanged!(language);
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull, reason: 'Session $s, $language');
      }
    }
    await tester.pumpWidget(const SizedBox());
    await flushProgressWrites(tester);
  });
}
