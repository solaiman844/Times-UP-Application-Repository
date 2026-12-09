import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:math_world/src/core/services/storage_service.dart';
import 'package:math_world/src/features/game_selection/models/session_curriculum.dart';
import 'package:math_world/src/features/game_selection/screens/session_assessment_screen.dart';
import 'package:math_world/src/features/game_selection/screens/session_menu_screen.dart';
import 'package:math_world/src/shared/widgets/game_button.dart';
import 'helpers/progress_test_helpers.dart';

void main() {
  final store = LearningStore.instance;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({'soundEffects': false});
    await store.initialize();
  });

  test(
    'all eight sessions unlock exactly the next sector and remember it',
    () async {
      await store.switchLearner('sequence');
      for (var session = 1; session <= 8; session++) {
        for (var completed = 0; completed <= 5; completed++) {
          expect(store.sessionProgressFor(session), completed);
          for (var activity = 1; activity <= 5; activity++) {
            expect(
              store.sessionActivityUnlocked(session, activity),
              activity <= completed + 1,
              reason:
                  'Session $session, completed $completed, activity $activity',
            );
          }
          if (completed < 4) {
            await store.completeSessionActivity(session, completed + 2);
            expect(store.sessionProgressFor(session), completed);
          }
          if (completed < 5) {
            await store.completeSessionActivity(session, completed + 1);
          }
        }
        await store.completeSessionActivity(session, 1);
        expect(store.sessionProgressFor(session), 5);
      }
      await store.switchLearner('sequence-other');
      for (var session = 1; session <= 8; session++) {
        expect(store.sessionProgressFor(session), 0);
      }
      await store.switchLearner('sequence');
      for (var session = 1; session <= 8; session++) {
        expect(store.sessionProgressFor(session), 5);
      }
    },
  );

  testWidgets('previously submitted final answers recover the Learn unlock', (
    tester,
  ) async {
    final items = SessionCurriculum.diagnostic(1);
    store.sessionProgress[1] = 0;
    store.sessionDrafts['1:diagnostic'] = {
      'index': 4,
      'checked': true,
      'correct': false,
      'answers': List.generate(
        5,
        (i) => {
          'item': i,
          'answer': 0,
          'expected': items[i].answer,
          'correct': false,
        },
      ),
    };
    await tester.pumpWidget(
      const MaterialApp(
        home: SessionAssessmentScreen(sessionNumber: 1, diagnostic: true),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await flushProgressWrites(
      tester,
      until: () => find.text('Activity complete!').evaluate().isNotEmpty,
    );
    expect(store.sessionProgressFor(1), 1);
    expect(find.text('Activity complete!'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'final diagnostic submission unlocks Learn in every session menu',
    (tester) async {
      await tester.runAsync(() => store.switchLearner('diagnostic-sequence'));
      for (var session = 1; session <= 8; session++) {
        final items = SessionCurriculum.diagnostic(session);
        store.sessionDrafts['$session:diagnostic'] = {
          'index': 4,
          'answers': List.generate(
            4,
            (index) => {
              'item': index,
              'answer': items[index].answer,
              'expected': items[index].answer,
              'correct': true,
            },
          ),
        };
        await tester.pumpWidget(
          MaterialApp(
            home: SessionAssessmentScreen(
              key: ValueKey(session),
              sessionNumber: session,
              diagnostic: true,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        await tester.ensureVisible(
          find.byKey(ValueKey('answer-choice-${items.last.answer}')),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(
          find.byKey(ValueKey('answer-choice-${items.last.answer}')),
        );
        await tester.pump();
        await tester.ensureVisible(find.text('SUBMIT ANSWER'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.runAsync(() async {
          await tester.tap(find.text('SUBMIT ANSWER'));
          await Future<void>.delayed(const Duration(milliseconds: 40));
        });
        await tester.pump();
        expect(find.text('Results in 3s'), findsOneWidget);
        await tester.pump(const Duration(seconds: 3));
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await tester.pump(const Duration(milliseconds: 100));
        await flushProgressWrites(
          tester,
          until: () => find.text('Activity complete!').evaluate().isNotEmpty,
        );
        expect(find.text('Activity complete!'), findsOneWidget);
        expect(store.sessionProgressFor(session), 1);
        await tester.pumpWidget(
          MaterialApp(
            home: SessionMenuScreen(
              key: ValueKey('menu-$session'),
              sessionNumber: session,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          tester
              .widget<GameMenuButton>(
                find.widgetWithText(GameMenuButton, 'LEARN'),
              )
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
      }
      await tester.pumpWidget(const SizedBox());
    },
  );
}
