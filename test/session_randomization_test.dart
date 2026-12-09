import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:math_world/src/core/services/graphics_settings.dart';
import 'package:math_world/src/core/services/storage_service.dart';
import 'package:math_world/src/features/game_selection/models/session_curriculum.dart';
import 'package:math_world/src/features/game_selection/models/session_problem_bank.dart';
import 'package:math_world/src/features/game_selection/screens/session_assessment_screen.dart';
import 'package:math_world/src/features/game_selection/screens/session_activity_screen.dart';
import 'package:math_world/src/features/game_selection/screens/session_workshop_screen.dart';
import 'package:math_world/src/features/game_selection/screens/session_widgets.dart';
import 'package:math_world/src/shared/widgets/sculpted_math.dart';
import 'helpers/progress_test_helpers.dart';

void main() {
  final store = LearningStore.instance;
  var learner = 0;
  setUpAll(() async {
    GraphicsSettings.quality.value = 'Low';
    SharedPreferences.setMockInitialValues({'soundEffects': false});
    await store.initialize();
  });
  setUp(() async {
    await store.switchLearner('random-${++learner}');
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SessionAssessmentScreen(sessionNumber: 1, diagnostic: true),
      ),
    );
    await tester.pumpAndSettle();
  }

  List<int> choices(WidgetTester tester) => tester
      .widgetList<AnswerChoiceTile>(find.byType(AnswerChoiceTile))
      .map((choice) => choice.answer)
      .toList();

  testWidgets(
    'fresh rounds and choices survive learner switching and reopening',
    (tester) async {
      final id = store.learner;
      await open(tester);
      await flushProgressWrites(tester);
      final snapshot = jsonEncode(store.sessionDrafts['1:diagnostic']);
      final first = tester
          .widget<ProductDisplay>(find.byType(ProductDisplay))
          .item;
      final order = choices(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await store.switchLearner('random-other');
        expect(store.sessionDrafts['1:diagnostic'], isNull);
        await store.switchLearner(id);
      });
      await open(tester);
      expect(jsonEncode(store.sessionDrafts['1:diagnostic']), snapshot);
      expect(
        tester
            .widget<ProductDisplay>(find.byType(ProductDisplay))
            .item
            .toJson(),
        first.toJson(),
      );
      expect(choices(tester), order);
      tester
          .widget<DropdownButton<LessonLanguage>>(
            find.byType(DropdownButton<LessonLanguage>),
          )
          .onChanged!(LessonLanguage.filipino);
      await tester.pump();
      expect(choices(tester), order);
      await tester.pumpWidget(const SizedBox());
      await flushProgressWrites(tester);
    },
  );

  testWidgets('an old unfinished draft keeps its original question order', (
    tester,
  ) async {
    store.sessionDrafts['1:diagnostic'] = {'index': 2};
    await open(tester);
    expect(
      tester.widget<ProductDisplay>(find.byType(ProductDisplay)).item.toJson(),
      SessionCurriculum.diagnostic(1)[2].toJson(),
    );
    expect(find.text('Item 3 of 5 • 0 points'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await flushProgressWrites(tester);
  });

  testWidgets('simulation challenges use and resume their shuffled bank', (
    tester,
  ) async {
    Future<void> openSimulation() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: SessionWorkshopScreen(
            sessionNumber: 3,
            activity: SessionActivity.simulate,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await openSimulation();
    await flushProgressWrites(tester);
    final initial = store.sessionDrafts['3:simulate:workshop'] as Map;
    final bank = initial['challengeProblems'] as List;
    expect(bank, hasLength(30));
    for (var index = 0; index < 2; index++) {
      await tester.ensureVisible(find.text('TRY A CHALLENGE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('TRY A CHALLENGE'));
      await tester.pumpAndSettle();
      await flushProgressWrites(tester);
      final draft = store.sessionDrafts['3:simulate:workshop'] as Map;
      expect(draft['a'], (bank[index] as Map)['a']);
      expect(draft['b'], (bank[index] as Map)['b']);
      expect(draft['challenge'], index + 1);
    }
    final snapshot = jsonEncode(store.sessionDrafts['3:simulate:workshop']);
    await tester.pumpWidget(const SizedBox());
    await openSimulation();
    expect(jsonEncode(store.sessionDrafts['3:simulate:workshop']), snapshot);
    await tester.pumpWidget(const SizedBox());
    await flushProgressWrites(tester);
  });

  test('every Explore path provides a 30-question shuffle pool', () {
    for (var session = 1; session <= 8; session++) {
      for (var section = 0; section < 3; section++) {
        final bank = SessionProblemBank.explore(session, section);
        expect(bank, hasLength(30));
        expect(bank.map(SessionProblemBank.identity).toSet(), hasLength(30));
      }
    }
  });

  testWidgets(
    'Explore hides base choices and keeps five-question progress across paths',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: SessionWorkshopScreen(
            sessionNumber: 1,
            activity: SessionActivity.explore,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('CHOOSE WHAT TO EXPLORE'), findsOneWidget);
      expect(find.text('Skip-Count Strip'), findsWidgets);
      expect(find.text('Array Builder'), findsOneWidget);
      expect(find.text('Complete the Row'), findsOneWidget);
      await tester.tap(
        find.widgetWithText(SessionReferenceButton, 'Skip-Count Strip').last,
      );
      await tester.pumpAndSettle();
      await flushProgressWrites(tester);

      var draft = store.sessionDrafts['1:explore:workshop'] as Map;
      final banks = draft['exploreBanks'] as List;
      expect(banks, hasLength(3));
      expect((banks[0] as List), hasLength(30));
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.text('PROBLEM 1 OF 5'), findsOneWidget);

      Future<void> solveCurrent() async {
        draft = store.sessionDrafts['1:explore:workshop'] as Map;
        final section = draft['exploreSection'] as int;
        final serial = draft['exploreSerial'] as int;
        final bank = (draft['exploreBanks'] as List)[section] as List;
        final answer = (bank[serial] as Map)['answer'] as int;
        await tester.ensureVisible(find.byType(TextField));
        await tester.enterText(find.byType(TextField), '$answer');
        await tester.ensureVisible(find.text('CHECK'));
        await tester.tap(find.text('CHECK'));
        await tester.pumpAndSettle();
        await flushProgressWrites(tester);
      }

      await solveCurrent();
      expect(
        (store.sessionDrafts['1:explore:workshop'] as Map)['exploreSolved'],
        1,
      );
      await tester.ensureVisible(find.text('NEXT PROBLEM'));
      await tester.tap(find.text('NEXT PROBLEM'));
      await tester.pumpAndSettle();
      tester
          .widget<SessionReferenceButton>(
            find.widgetWithText(SessionReferenceButton, 'CHANGE PART'),
          )
          .onPressed!();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Array Builder'));
      await tester.pumpAndSettle();
      await flushProgressWrites(tester);
      expect(find.text('PROBLEM 2 OF 5'), findsOneWidget);

      for (var solved = 2; solved <= 5; solved++) {
        await solveCurrent();
        if (solved < 5) {
          await tester.ensureVisible(find.text('NEXT PROBLEM'));
          await tester.tap(find.text('NEXT PROBLEM'));
          await tester.pumpAndSettle();
        }
      }
      expect(
        (store.sessionDrafts['1:explore:workshop'] as Map)['exploreSolved'],
        5,
      );
      expect(find.text('GO BACK TO SESSION'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await flushProgressWrites(tester);
    },
  );

  testWidgets('retry draws a new round and preserves the completed snapshot', (
    tester,
  ) async {
    final old = SessionProblemBank.draw(
      1,
      diagnostic: true,
      random: Random(42),
    );
    final problems = old.map((item) => item.toJson()).toList();
    store.sessionDrafts['1:diagnostic'] = {
      'id': 'completed-random-attempt',
      'problems': problems,
      'choiceSeed': 123,
      'index': 4,
      'checked': true,
      'answers': [
        for (var i = 0; i < old.length; i++)
          {'item': i, 'answer': 0, 'expected': old[i].answer, 'correct': false},
      ],
    };
    await open(tester);
    await tester.pump(const Duration(seconds: 3));
    await flushProgressWrites(
      tester,
      until: () => find.text('Activity complete!').evaluate().isNotEmpty,
    );
    final record = jsonEncode(store.sessionRecords.single);
    expect(store.sessionRecords.single['problems'], problems);
    await tester.ensureVisible(find.text('TRY AGAIN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TRY AGAIN'));
    await tester.pumpAndSettle();
    await flushProgressWrites(tester);
    final next = store.sessionDrafts['1:diagnostic'] as Map;
    expect(next['id'], isNot('completed-random-attempt'));
    expect(next['problems'], hasLength(5));
    expect(next['problems'], isNot(problems));
    expect(next['answers'], isEmpty);
    expect(next['index'], 0);
    expect(jsonEncode(store.sessionRecords.single), record);
    await tester.pumpWidget(const SizedBox());
    await flushProgressWrites(tester);
  });
}
