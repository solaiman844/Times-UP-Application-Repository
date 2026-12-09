import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:math_world/src/core/services/graphics_settings.dart';
import 'package:math_world/src/core/services/storage_service.dart';
import 'package:math_world/src/features/settings/screens/about_screen.dart';
import 'package:math_world/src/features/game_selection/models/session_curriculum.dart';
import 'package:math_world/src/features/game_selection/screens/game_selection_screen.dart';
import 'package:math_world/src/features/game_selection/screens/session_activity_screen.dart';
import 'package:math_world/src/features/game_selection/screens/session_assessment_screen.dart';
import 'package:math_world/src/features/game_selection/screens/session_menu_screen.dart';
import 'package:math_world/src/features/game_selection/screens/session_widgets.dart';
import 'package:math_world/src/features/game_selection/screens/session_workshop_screen.dart';
import 'package:math_world/src/shared/widgets/sculpted_math.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final store = LearningStore.instance;

  setUpAll(() async {
    GraphicsSettings.quality.value = 'Low';
    SharedPreferences.setMockInitialValues({'soundEffects': false});
    await store.initialize();
  });

  setUp(() async {
    await store.setReviewModeEnabled(false);
    await store.switchLearner('review-test');
    store.highestUnlocked = 2;
    store.adventureHighestUnlocked = 3;
    store.sessionProgress = {1: 2};
    store.sessionDrafts.clear();
    store.sessionRecords.clear();
    await store.save();
  });

  tearDown(() => store.setReviewModeEnabled(false));

  test('review access persists locally and restores earned locks', () async {
    final before = jsonDecode(await store.exportBackup())['data'];
    await store.setReviewModeEnabled(true);
    expect(
      (await SharedPreferences.getInstance()).getBool('reviewModeEnabled'),
      true,
    );
    for (var level = 1; level <= 4; level++) {
      expect(store.unlocked(level), true);
    }
    for (var level = 1; level <= 40; level++) {
      expect(store.adventureUnlocked(level), true);
    }
    for (var session = 1; session <= 8; session++) {
      for (var activity = 1; activity <= 5; activity++) {
        expect(store.sessionActivityUnlocked(session, activity), true);
      }
    }
    expect(store.unlocked(0), false);
    expect(store.unlocked(5), false);
    expect(store.adventureUnlocked(41), false);
    expect(store.sessionActivityUnlocked(9, 1), false);
    expect(jsonDecode(await store.exportBackup())['data'], before);
    // Reviewing a later sector must not jump the earned sequence.
    await store.completeSessionActivity(8, 5);
    expect(store.sessionProgressFor(8), 0);
    await store.switchLearner('review-other');
    expect(store.reviewModeEnabled, true);
    await store.switchLearner('review-test');
    await store.setReviewModeEnabled(false);
    expect(store.unlocked(2), true);
    expect(store.unlocked(3), false);
    expect(store.adventureUnlocked(3), true);
    expect(store.adventureUnlocked(4), false);
    expect(store.sessionActivityUnlocked(1, 3), true);
    expect(store.sessionActivityUnlocked(1, 4), false);
    expect(jsonDecode(await store.exportBackup())['data'], before);
  });

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(finder);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
  }

  testWidgets('square question button opens modal and toggles all access', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    final button = find.byKey(const ValueKey('review-mode-button'));
    await tester.scrollUntilVisible(button, 300);
    expect(tester.getSize(button), const Size(48, 48));
    await tap(tester, button);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tap(tester, find.text('UNLOCK EVERYTHING'));
    expect(store.reviewModeEnabled, true);
    expect(find.text('Review mode is ON'), findsOneWidget);
    await tap(tester, find.text('RESTORE NORMAL LOCKS'));
    expect(store.reviewModeEnabled, false);
    expect(find.text('Review mode is OFF'), findsOneWidget);
    await tap(tester, find.text('CLOSE'));
    expect(find.byType(AlertDialog), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('last session opens and all five activity buttons are usable', (
    tester,
  ) async {
    await store.setReviewModeEnabled(true);
    await tester.pumpWidget(const MaterialApp(home: GameSelectionScreen()));
    await tester.scrollUntilVisible(find.text('SESSION 8'), 400);
    await tap(tester, find.text('SESSION 8'));
    expect(find.byType(SessionMenuScreen), findsOneWidget);
    for (final label in [
      'DIAGNOSTIC',
      'LEARN',
      'EXPLORE',
      'SIMULATE',
      'PLAY',
    ]) {
      final activity = find.text(label);
      await tester.scrollUntilVisible(activity, 250);
      final pointer = find
          .ancestor(of: activity, matching: find.byType(AbsorbPointer))
          .first;
      expect(tester.widget<AbsorbPointer>(pointer).absorbing, false);
    }
    expect(store.sessionProgressFor(8), 0);
    // Group assessments sit above the lab; returning must skip the lab too.
    await tap(tester, find.text('SIMULATE'));
    await tap(tester, find.text('EASY'));
    await tap(tester, find.text('PREVIEW GROUP ACTIVITY'));
    for (
      var question = 0;
      question < SessionCurriculum.group('easy').length;
      question++
    ) {
      final item = tester
          .widget<ProductDisplay>(find.byType(ProductDisplay))
          .item;
      final fields = find.byType(TextField);
      final answers = [
        item.a! * (item.b! % 10),
        item.a! * (item.b! ~/ 10) * 10,
        item.answer,
      ];
      for (var field = 0; field < answers.length; field++) {
        await tester.enterText(fields.at(field), '${answers[field]}');
      }
      tester
          .widget<GlossySubmitButton>(find.byType(GlossySubmitButton))
          .onPressed!();
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
    }
    await tap(tester, find.text('GO BACK TO SESSION'));
    expect(find.byType(SessionMenuScreen), findsOneWidget);
    expect(
      tester
          .widget<SessionMenuScreen>(find.byType(SessionMenuScreen))
          .sessionNumber,
      8,
    );
    expect(find.byType(SessionWorkshopScreen), findsNothing);
    expect(find.byType(SessionAssessmentScreen), findsNothing);
    expect(find.text('PAUSE'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'completed lesson saves progress and returns directly to its session',
    (tester) async {
      store.sessionProgress[2] = 1;
      store.sessionDrafts['2:learn:workshop'] = {
        'page': SessionCurriculum.lesson(2).length - 1,
        'learnCounts': {
          for (var page = 0; page < SessionCurriculum.lesson(2).length; page++)
            '$page': 3,
        },
      };
      await tester.pumpWidget(
        const MaterialApp(home: SessionMenuScreen(sessionNumber: 2)),
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text('LEARN'));
      await tap(tester, find.text('GO BACK TO SESSION'));
      expect(store.sessionProgressFor(2), 2);
      expect(store.sessionRecords.last['sector'], 'learn');
      expect(find.byType(SessionMenuScreen), findsOneWidget);
      expect(find.byType(SessionWorkshopScreen), findsNothing);
      expect(find.text('PAUSE'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Explore and Simulate completion buttons return without opening pause',
    (tester) async {
      await store.setReviewModeEnabled(true);
      for (final label in ['EXPLORE', 'SIMULATE']) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(label),
            home: const SessionMenuScreen(sessionNumber: 2),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text(label), 250);
        await tap(tester, find.text(label));
        await tap(tester, find.text('GO BACK TO SESSION'));
        expect(find.byType(SessionMenuScreen), findsOneWidget);
        expect(find.byType(SessionWorkshopScreen), findsNothing);
        expect(find.text('PAUSE'), findsNothing);
      }
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'every lesson page can be reviewed without practice or draft changes',
    (tester) async {
      await store.setReviewModeEnabled(true);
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
        await tester.pumpAndSettle();
        for (
          var page = 1;
          page < SessionCurriculum.lesson(session).length;
          page++
        ) {
          final next = session == 2
              ? find.widgetWithText(SessionReferenceButton, 'NEXT PAGE')
              : find.byWidgetPredicate(
                  (widget) =>
                      widget is LessonAction && widget.label == 'NEXT PAGE',
                );
          if (session == 2) {
            expect(
              tester.widget<SessionReferenceButton>(next).onPressed,
              isNotNull,
            );
          } else {
            expect(tester.widget<LessonAction>(next).onPressed, isNotNull);
          }
          await tap(tester, next);
        }
        final finish = session == 2
            ? find.widgetWithText(SessionReferenceButton, 'GO BACK TO SESSION')
            : find.byWidgetPredicate(
                (widget) =>
                    widget is LessonAction &&
                    widget.label == 'GO BACK TO SESSION',
              );
        if (session == 2) {
          expect(
            tester.widget<SessionReferenceButton>(finish).onPressed,
            isNotNull,
          );
        } else {
          expect(tester.widget<LessonAction>(finish).onPressed, isNotNull);
        }
        expect(store.sessionDrafts, isEmpty);
        expect(store.sessionRecords, isEmpty);
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'review diagnostic advances automatically without changing earned progress',
    (tester) async {
      await store.setReviewModeEnabled(true);
      await tester.pumpWidget(
        const MaterialApp(
          home: SessionAssessmentScreen(sessionNumber: 8, diagnostic: true),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('PREVIEW NEXT'), findsNothing);
      for (
        var question = 0;
        question < SessionCurriculum.diagnostic(8).length;
        question++
      ) {
        final item = tester
            .widget<ProductDisplay>(find.byType(ProductDisplay))
            .item;
        tester
            .widget<AnswerChoiceTile>(
              find.byKey(ValueKey('answer-choice-${item.answer}')),
            )
            .onPressed!();
        await tester.pump();
        tester
            .widget<GlossySubmitButton>(find.byType(GlossySubmitButton))
            .onPressed!();
        await tester.pump();
        await tester.pump(const Duration(seconds: 3));
        await tester.pump();
      }
      expect(find.text('Activity complete!'), findsOneWidget);
      expect(store.sessionProgressFor(8), 0);
      expect(store.sessionRecords, isEmpty);
      expect(store.sessionDrafts, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
