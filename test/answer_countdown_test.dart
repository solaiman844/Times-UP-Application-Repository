import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:math_world/src/core/services/graphics_settings.dart';
import 'package:math_world/src/core/services/storage_service.dart';
import 'package:math_world/src/features/game_selection/models/session_curriculum.dart';
import 'package:math_world/src/features/game_selection/screens/session_assessment_screen.dart';
import 'package:math_world/src/features/game_selection/screens/session_widgets.dart';
import 'package:math_world/src/shared/widgets/sculpted_math.dart';
import 'helpers/progress_test_helpers.dart';

void main() {
  final store = LearningStore.instance;
  late SessionItem item;
  setUpAll(() async {
    GraphicsSettings.quality.value = 'Low';
    SharedPreferences.setMockInitialValues({'soundEffects': false});
    await store.initialize();
  });
  setUp(() async {
    await store.switchLearner('countdown');
    store.sessionDrafts.clear();
    store.sessionRecords.clear();
    store.sessionProgress.clear();
    await store.setReviewModeEnabled(false);
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: SessionAssessmentScreen(sessionNumber: 1)),
    );
    await tester.pumpAndSettle();
    item = tester.widget<ProductDisplay>(find.byType(ProductDisplay)).item;
    expect(find.text('PREVIEW NEXT'), findsNothing);
    expect(find.text('NEXT'), findsNothing);
    final hint = tester.getRect(find.byKey(const ValueKey('question-hint')));
    final title = tester.getRect(find.text('Multiplication Table Explorer'));
    expect(hint.center.dx, greaterThan(title.center.dx));
  }

  Future<void> submit(WidgetTester tester, int answer) async {
    final choice = find.byKey(ValueKey('answer-choice-$answer'));
    await tester.ensureVisible(choice);
    await tester.tap(choice);
    await tester.pump();
    await tester.ensureVisible(find.text('SUBMIT ANSWER'));
    await tester.runAsync(() async {
      await tester.tap(find.text('SUBMIT ANSWER'));
      await Future<void>.delayed(const Duration(milliseconds: 40));
    });
    await tester.pump();
  }

  testWidgets(
    'correct answer stays visible for three seconds and advances once',
    (tester) async {
      await open(tester);
      final submitAgain = tester
          .widget<GlossySubmitButton>(find.byType(GlossySubmitButton))
          .onPressed!;
      await submit(tester, item.answer);
      submitAgain();
      await tester.pump();
      expect(find.text('Correct! Well done.'), findsOneWidget);
      expect(find.text('Correct answer: ${item.answer}'), findsOneWidget);
      expect(find.text('Next problem in 3s'), findsOneWidget);
      expect(find.text('NEXT'), findsNothing);
      expect(find.text('TRY AGAIN'), findsNothing);
      expect(
        tester
            .widget<AnswerChoiceTile>(
              find.byKey(ValueKey('answer-choice-${item.answer}')),
            )
            .onPressed,
        isNull,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Next problem in 2s'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Next problem in 1s'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 999));
      expect(find.text('Item 1 of 10 • 10 points'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 40));
      });
      await tester.pump();
      expect(find.text('Item 2 of 10 • 10 points'), findsOneWidget);
      expect(find.text('SUBMIT ANSWER'), findsOneWidget);
      expect(find.text('Correct! Well done.'), findsNothing);
      await tester.pump(const Duration(seconds: 4));
      expect(find.text('Item 2 of 10 • 10 points'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await flushProgressWrites(tester);
    },
  );

  testWidgets(
    'wrong answer reveals the correct answer and advances without awarding points',
    (tester) async {
      await open(tester);
      final wrong = tester
          .widgetList<AnswerChoiceTile>(find.byType(AnswerChoiceTile))
          .firstWhere((tile) => tile.answer != item.answer)
          .answer;
      await submit(tester, wrong);
      expect(find.text('Not quite. Keep trying!'), findsOneWidget);
      expect(find.text('Correct answer: ${item.answer}'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 40));
      });
      await tester.pump();
      expect(find.text('Item 2 of 10 • 0 points'), findsOneWidget);
      final draft = store.sessionDrafts['1:play:hard'] as Map;
      expect((draft['answers'] as List).single['correct'], false);
      expect((draft['answers'] as List).single['answer'], wrong);
      await tester.pumpWidget(const SizedBox());
      await flushProgressWrites(tester);
    },
  );

  testWidgets('submitting without an answer does not start a countdown', (
    tester,
  ) async {
    await open(tester);
    await tester.ensureVisible(find.text('SUBMIT ANSWER'));
    await tester.pump();
    await tester.tap(find.text('SUBMIT ANSWER'));
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('Choose or enter an answer first.'), findsOneWidget);
    expect(find.text('Item 1 of 10 • 0 points'), findsOneWidget);
    expect(find.text('Next problem in 3s'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await flushProgressWrites(tester);
  });

  testWidgets(
    'countdown waits while a dialog is open or app is in background',
    (tester) async {
      await open(tester);
      await submit(tester, item.answer);
      final context = tester.element(find.byType(SessionAssessmentScreen));
      unawaited(
        showDialog<void>(
          context: context,
          builder: (_) => const AlertDialog(title: Text('Paused')),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      Navigator.of(context).pop();
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 4));
      expect(find.text('Next problem in 3s'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Item 2 of 10 • 10 points'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await flushProgressWrites(tester);
    },
  );

  testWidgets('leaving the screen cancels the pending automatic advance', (
    tester,
  ) async {
    await open(tester);
    await submit(tester, item.answer);
    await tester.pumpWidget(const SizedBox());
    await flushProgressWrites(tester);
    await tester.pump(const Duration(seconds: 4));
    expect(tester.takeException(), isNull);
  });
}
