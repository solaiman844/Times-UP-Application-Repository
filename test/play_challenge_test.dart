import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:math_world/src/core/services/storage_service.dart';
import 'package:math_world/src/core/services/graphics_settings.dart';
import 'package:math_world/src/core/math_engine/regrouping_checker.dart';
import 'package:math_world/src/shared/models/question.dart';
import 'package:math_world/src/shared/widgets/sculpted_math.dart';
import 'package:math_world/src/features/game_selection/models/play_challenge.dart';
import 'package:math_world/src/features/game_selection/models/session_curriculum.dart';
import 'package:math_world/src/features/game_selection/models/session_problem_bank.dart';
import 'package:math_world/src/features/game_selection/screens/session_assessment_screen.dart';
import 'package:math_world/src/features/game_selection/screens/falling_product_stage.dart';
import 'package:math_world/src/features/game_selection/screens/session_widgets.dart';
import 'package:math_world/src/features/game_selection/screens/motive_burst.dart';
import 'helpers/progress_test_helpers.dart';

void main() {
  final store = LearningStore.instance;
  setUpAll(() async {
    GraphicsSettings.quality.value = 'Low';
    SharedPreferences.setMockInitialValues({'soundEffects': false});
    await store.initialize();
  });

  test(
    'carry challenge has 30 unique accurate questions and balanced rounds',
    () {
      final bank = SessionProblemBank.carryChallenge();
      expect(bank.map(SessionProblemBank.identity).toSet(), hasLength(30));
      for (final item in bank) {
        expect(item.answer == 1, needsRegrouping(Question(item.a!, item.b!)));
      }
      final round = SessionProblemBank.draw(2, random: Random(3));
      expect(round.where((item) => item.answer == 1), hasLength(5));
      expect(round.where((item) => item.answer == 0), hasLength(5));
    },
  );

  test('streak and near-miss motives use the requested assets', () {
    for (var streak = 1; streak <= 5; streak++) {
      expect(
        PlayChallenge.motive(
          correct: true,
          streak: streak,
          index: 0,
          expected: 42,
        ),
        ['good', 'great', 'very_good', 'awesome', 'excellent'][streak - 1],
      );
    }
    expect(PlayChallenge.requiredCorrect(5), 4);
    expect(PlayChallenge.requiredCorrect(10), 8);
    expect(PlayChallenge.requiredCorrect(20), 16);
    expect(
      PlayChallenge.motive(
        correct: false,
        streak: 0,
        index: 0,
        expected: 42,
        given: 32,
      ),
      'motive_almost',
    );
    expect(
      PlayChallenge.motive(
        correct: false,
        streak: 0,
        index: 1,
        expected: 42,
        given: 50,
      ),
      'motive_nice_try',
    );
    expect(
      PlayChallenge.motive(
        correct: false,
        streak: 0,
        index: 0,
        expected: 42,
        given: 31,
      ),
      'motive_opss',
    );
    expect(
      PlayChallenge.motive(
        correct: false,
        streak: 0,
        index: 2,
        expected: 1,
        given: 0,
        numeric: false,
      ),
      'motive_keep_going',
    );
  });

  testWidgets('motive popup fades out after one second', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MotiveBurst(asset: 'good', imageKey: ValueKey('popup-image')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(
      tester.widget<Opacity>(find.byType(Opacity)).opacity,
      inExclusiveRange(0.0, 1.0),
    );
    await tester.pump(const Duration(milliseconds: 201));
    expect(find.byKey(const ValueKey('popup-image')), findsNothing);
  });

  Future<void> seed(WidgetTester tester, int session, {int seconds = 1}) async {
    await tester.runAsync(() async {
      await store.switchLearner('challenge-$session-$seconds');
    });
    store.sessionProgress[session] = 4;
    store.sessionDrafts['$session:play:hard'] = {
      'playVersion': 2,
      'timeLeft': seconds,
      'index': 0,
      'problems': [
        (session == 2
                ? SessionProblemBank.carryChallenge().first
                : SessionItem.product(23, 3))
            .toJson(),
      ],
      if (session >= 7) ...{'group': 'Team', 'members': 'Ana, Ben, Carla'},
    };
    await tester.pumpWidget(
      MaterialApp(home: SessionAssessmentScreen(sessionNumber: session)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await flushProgressWrites(tester);
  }

  testWidgets(
    'timeouts save missed answers and never unlock failed Play in any session',
    (tester) async {
      for (var session = 1; session <= 8; session++) {
        await seed(tester, session);
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('TIME’S UP!'), findsOneWidget);
        final burstImage = find.descendant(
          of: find.byType(MotiveBurst),
          matching: find.byType(Image),
        );
        expect(burstImage, findsOneWidget);
        // Start the newly mounted overlay's ticker before advancing its clock.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1016));
        expect(burstImage, findsNothing);
        expect(find.text('TIME’S UP!'), findsOneWidget);
        expect(find.text('Results in 2s'), findsOneWidget);
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
        await flushProgressWrites(
          tester,
          until: () => find.text('GAME OVER — TRY AGAIN').evaluate().isNotEmpty,
        );
        await flushProgressWrites(tester);
        await tester.pump();
        final record = store.sessionRecords.singleWhere(
          (r) =>
              r['session'] == session &&
              r['sector'] == 'play' &&
              r['scope'] != 'group-member',
        );
        expect(record['passed'], false);
        expect((record['answers'] as List).single['timedOut'], true);
        expect((record['answers'] as List).single['answer'], isNull);
        expect(store.sessionProgress[session], 4);
        expect(find.text('GAME OVER — TRY AGAIN'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'Session $session');
        await tester.pumpWidget(const SizedBox());
        await flushProgressWrites(tester);
      }
    },
  );

  testWidgets('passing Play unlocks completion and uses number-only choices', (
    tester,
  ) async {
    await seed(tester, 1, seconds: 20);
    expect(find.byType(AnswerChoiceTile), findsNWidgets(4));
    await tester.ensureVisible(find.byKey(const ValueKey('answer-choice-69')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('answer-choice-69')));
    await tester.pump();
    await tester.ensureVisible(find.text('SUBMIT ANSWER'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('SUBMIT ANSWER'));
    await tester.pump();
    expect(find.byKey(const ValueKey('motive-0-good')), findsOneWidget);
    await tester.pump();
    expect(
      find.ancestor(
        of: find.byKey(const ValueKey('motive-0-good')),
        matching: find.byType(Scrollable),
      ),
      findsNothing,
    );
    await tester.pump(const Duration(milliseconds: 800));
    final burstOpacity = tester.widget<Opacity>(
      find.descendant(
        of: find.byType(MotiveBurst),
        matching: find.byType(Opacity),
      ),
    );
    expect(burstOpacity.opacity, inExclusiveRange(0.0, 1.0));
    await tester.pump(const Duration(milliseconds: 216));
    expect(find.byKey(const ValueKey('motive-0-good')), findsNothing);
    expect(find.text('Correct answer: 69'), findsOneWidget);
    expect(find.text('Results in 2s'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await flushProgressWrites(
      tester,
      until: () => find.text('CHALLENGE COMPLETE!').evaluate().isNotEmpty,
    );
    await flushProgressWrites(tester);
    expect(find.text('CHALLENGE COMPLETE!'), findsOneWidget);
    expect(
      store.sessionRecords.where((r) => r['sector'] == 'play').single['passed'],
      true,
    );
    await tester.pumpWidget(const SizedBox());
    await flushProgressWrites(tester);
  });

  testWidgets(
    'carry choices pause for hints and Session 3 uses a timed falling stage',
    (tester) async {
      await seed(tester, 2, seconds: 15);
      expect(find.byKey(const ValueKey('carry-choice-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('carry-choice-0')), findsOneWidget);
      expect(find.byType(AnswerChoiceTile), findsNothing);
      await tester.ensureVisible(find.text('HINT'));
      await tester.tap(find.text('HINT'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(seconds: 20));
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('play-time'), skipOffstage: false),
            )
            .data,
        '15s',
      );
      await tester.tap(find.text('BACK'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpWidget(const SizedBox());
      await flushProgressWrites(tester);
      await seed(tester, 3, seconds: 30);
      expect(find.byType(FallingProductStage), findsOneWidget);
      expect(find.byType(AnswerChoiceTile), findsNWidgets(3));
      await tester.pump(const Duration(seconds: 5));
      expect(
        tester
            .widget<FallingProductStage>(find.byType(FallingProductStage))
            .remaining,
        25,
      );
      await tester.pumpWidget(const SizedBox());
      await flushProgressWrites(tester);
    },
  );

  testWidgets('falling game fits a phone and ends after three missed answers', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() => store.switchLearner('falling-lives-test'));
    store.sessionProgress[3] = 4;
    store.sessionDrafts['3:play:hard'] = {
      'playVersion': 2,
      'timeLeft': 30,
      'index': 0,
      'problems': [
        for (var i = 0; i < 5; i++) SessionItem.product(23 + i, 3).toJson(),
      ],
    };
    await tester.pumpWidget(
      const MaterialApp(home: SessionAssessmentScreen(sessionNumber: 3)),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(FallingProductStage), findsOneWidget);
    expect(find.byType(AnswerChoiceTile), findsNWidgets(3));
    expect(find.bySemanticsLabel('Pause falling numbers'), findsOneWidget);
    expect(find.text('HINT').hitTestable(), findsOneWidget);
    final startPosition = tester.getTopLeft(find.byType(ProductDisplay)).dy;
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 800));
    expect(
      tester.getTopLeft(find.byType(ProductDisplay)).dy,
      greaterThan(startPosition),
    );
    for (final tile in tester.widgetList<AnswerChoiceTile>(
      find.byType(AnswerChoiceTile),
    )) {
      expect(
        find.byKey(ValueKey('answer-choice-${tile.answer}')).hitTestable(),
        findsOneWidget,
      );
    }
    await tester.tap(find.bySemanticsLabel('Pause falling numbers'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('PAUSE'), findsOneWidget);
    final pausedTime = tester
        .widget<Text>(find.byKey(const ValueKey('play-time')))
        .data;
    await tester.pump(const Duration(seconds: 3));
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('play-time'))).data,
      pausedTime,
    );
    await tester.ensureVisible(find.text('CONTINUE'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('CONTINUE'));
    await tester.pump(const Duration(milliseconds: 300));

    for (var missed = 0; missed < 3; missed++) {
      final answer = (23 + missed) * 3;
      final wrong = tester
          .widgetList<AnswerChoiceTile>(find.byType(AnswerChoiceTile))
          .firstWhere((tile) => tile.answer != answer);
      await tester.tap(find.byKey(ValueKey('answer-choice-${wrong.answer}')));
      await tester.pump();
      expect(find.text('Not quite. Keep trying!'), findsOneWidget);
      final heart = tester.widget<Image>(
        find.byKey(ValueKey('falling-life-${2 - missed}')),
      );
      expect(
        (heart.image as AssetImage).assetName,
        'assets/images/used_heart.png',
      );
      await tester.pump(const Duration(seconds: 3));
      await flushProgressWrites(
        tester,
        until: () => missed == 2
            ? find.text('GAME OVER — TRY AGAIN').evaluate().isNotEmpty
            : find.text('QUESTION ${missed + 2}/5').evaluate().isNotEmpty,
      );
    }
    final record = store.sessionRecords.singleWhere(
      (record) => record['session'] == 3 && record['sector'] == 'play',
    );
    expect(record['passed'], false);
    expect(record['answers'], hasLength(3));
    expect(store.sessionProgressFor(3), 4);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await flushProgressWrites(tester);
  });
}
