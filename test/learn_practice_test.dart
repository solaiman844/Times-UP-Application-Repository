import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:math_world/src/core/math_engine/regrouping_checker.dart';
import 'package:math_world/src/core/services/storage_service.dart';
import 'package:math_world/src/shared/models/question.dart';
import 'package:math_world/src/features/game_selection/models/session_curriculum.dart';
import 'package:math_world/src/features/game_selection/screens/session_activity_screen.dart';
import 'package:math_world/src/features/game_selection/screens/session_workshop_screen.dart';
import 'package:math_world/src/features/game_selection/screens/session_widgets.dart';

import 'helpers/progress_test_helpers.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({'soundEffects': false});
    await LearningStore.instance.initialize();
  });

  test('fresh practice fits the teaching topic in all eight sessions', () {
    for (var session = 1; session <= 8; session++) {
      SessionItem? previous;
      for (var index = 0; index < 100; index++) {
        final item = SessionCurriculum.learnPractice(session, index);
        expect(item.answer, greaterThanOrEqualTo(0));
        expect(item.answer, lessThanOrEqualTo(1000000));
        if (item.a != null) {
          final q = Question(item.a!, item.b!);
          if (session == 2) expect(needsRegrouping(q), isFalse);
          if (session == 3) expect(needsRegrouping(q), isTrue);
          if (session == 5 || session == 6) {
            expect(item.a, inInclusiveRange(100, 9999));
          }
          if (session == 6) expect(item.b, inInclusiveRange(10, 99));
          if (session <= 5) expect(item.answer, q.answer);
        }
        if (previous != null) {
          expect(
            '${item.a}:${item.b}:${item.prompt.en}',
            isNot('${previous.a}:${previous.b}:${previous.prompt.en}'),
          );
        }
        previous = item;
      }
    }
  });

  Future<void> tapAction(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() async {
      await tester.tap(find.text(label));
      await Future<void>.delayed(const Duration(milliseconds: 40));
    });
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets(
    'checking and advancing gives a fresh problem in every Learn screen',
    (tester) async {
      tester.view.physicalSize = const Size(600, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (var session = 1; session <= 8; session++) {
        await tester.pumpWidget(
          MaterialApp(
            home: SessionWorkshopScreen(
              key: ValueKey(session),
              sessionNumber: session,
              activity: SessionActivity.learn,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        if (session == 2) await tapAction(tester, 'PRACTICE');
        final first = tester
            .widgetList<ProductDisplay>(find.byType(ProductDisplay))
            .last
            .item;
        await tester.enterText(find.byType(TextField), '${first.answer}');
        await tapAction(tester, 'CHECK');
        expect(find.text('Correct! Well done.'), findsOneWidget);
        expect(
          session == 2
              ? find.textContaining('1/3 checked')
              : find.text('1 of 3 problems checked on this page'),
          findsOneWidget,
        );
        await tapAction(tester, session == 2 ? 'NEXT' : 'NEXT PROBLEM');
        final second = tester
            .widgetList<ProductDisplay>(find.byType(ProductDisplay))
            .last
            .item;
        expect(
          '${second.a}:${second.b}:${second.prompt.en}',
          isNot('${first.a}:${first.b}:${first.prompt.en}'),
        );
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isEmpty,
        );
        final saved =
            LearningStore.instance.sessionDrafts['$session:learn:workshop']
                as Map;
        expect(saved['learnSerial'], 1);
        expect(saved['learnProblems'], hasLength(30));
        expect(
          (saved['responses'] as List).single['explanation'],
          first.explanation.en,
        );
        expect((saved['learnCounts'] as Map)['0'], 1);
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox());
      await flushProgressWrites(tester);
    },
  );

  testWidgets(
    'retry does not count a problem twice and three checks enable the next page',
    (tester) async {
      tester.view.physicalSize = const Size(600, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      LearningStore.instance.sessionDrafts.remove('2:learn:workshop');
      await tester.pumpWidget(
        const MaterialApp(
          home: SessionWorkshopScreen(
            sessionNumber: 2,
            activity: SessionActivity.learn,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tapAction(tester, 'PRACTICE');
      await tester.enterText(find.byType(TextField), '0');
      await tapAction(tester, 'CHECK');
      await tapAction(tester, 'TRY AGAIN');
      final item = tester
          .widgetList<ProductDisplay>(find.byType(ProductDisplay))
          .last
          .item;
      await tester.enterText(find.byType(TextField), '${item.answer}');
      await tapAction(tester, 'CHECK');
      expect(find.textContaining('1/3 checked'), findsOneWidget);
      for (var index = 1; index <= 2; index++) {
        await tapAction(tester, 'NEXT');
        await tester.enterText(
          find.byType(TextField),
          '${tester.widgetList<ProductDisplay>(find.byType(ProductDisplay)).last.item.answer}',
        );
        await tapAction(tester, 'CHECK');
      }
      expect(find.textContaining('3/3 checked'), findsOneWidget);
      await tapAction(tester, 'LESSON');
      await tapAction(tester, 'NEXT PAGE');
      expect(find.textContaining('PAGE 2 / 4'), findsOneWidget);
      expect(find.textContaining('0/3 checked'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await flushProgressWrites(tester);
    },
  );

  testWidgets('session 2 lesson and practice use animated place-value arrays', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    LearningStore.instance.sessionDrafts['2:learn:workshop'] = {
      'learnProblems': [
        SessionItem.product(23, 3).toJson(),
        SessionItem.product(124, 2).toJson(),
      ],
    };
    await tester.pumpWidget(
      const MaterialApp(
        home: SessionWorkshopScreen(
          sessionNumber: 2,
          activity: SessionActivity.learn,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('ROW / COLUMN LESSON'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tapAction(tester, 'PRACTICE');
    expect(find.text('ROW / COLUMN PRACTICE'), findsOneWidget);
    expect(find.text('TENS'), findsOneWidget);
    expect(find.text('ONES'), findsOneWidget);

    await tapAction(tester, 'HINT');
    expect(
      find.byKey(const ValueKey('hint-equation-3 × 3 = 9')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('hint-row-column-array')), findsOneWidget);
    await tapAction(tester, 'NEXT STEP');
    expect(
      find.byKey(const ValueKey('hint-equation-2 × 3 = 6')),
      findsOneWidget,
    );
    await tapAction(tester, 'BACK');

    await tapAction(tester, 'RESET');
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), '69');
    await tapAction(tester, 'CHECK');
    expect(find.textContaining('1/3 checked'), findsOneWidget);
    await tapAction(tester, 'NEXT');
    expect(find.text('HUNDREDS'), findsOneWidget);
    await tapAction(tester, 'HINT');
    expect(
      find.byKey(const ValueKey('hint-equation-4 × 2 = 8')),
      findsOneWidget,
    );
    await tapAction(tester, 'BACK');
    await tester.pumpWidget(const SizedBox());
    await flushProgressWrites(tester);
  });

  testWidgets('session 2 lesson and practice fit on a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    LearningStore.instance.sessionDrafts['2:learn:workshop'] = {
      'learnProblems': [SessionItem.product(23, 3).toJson()],
    };
    await tester.pumpWidget(
      const MaterialApp(
        home: SessionWorkshopScreen(
          sessionNumber: 2,
          activity: SessionActivity.learn,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('PRACTICE').hitTestable(), findsOneWidget);
    expect(find.text('NEXT PAGE').hitTestable(), findsOneWidget);
    await tester.tap(find.text('PRACTICE'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('HINT').hitTestable(), findsOneWidget);
    expect(find.text('LESSON').hitTestable(), findsOneWidget);
    expect(find.text('CHECK').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await flushProgressWrites(tester);
  });
}
