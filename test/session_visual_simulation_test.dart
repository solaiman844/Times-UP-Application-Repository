import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:math_world/src/core/services/graphics_settings.dart';
import 'package:math_world/src/core/services/storage_service.dart';
import 'package:math_world/src/features/game_selection/screens/session_activity_screen.dart';
import 'package:math_world/src/features/game_selection/screens/session_menu_screen.dart';
import 'package:math_world/src/features/game_selection/models/session_problem_bank.dart';
import 'package:math_world/src/features/game_selection/screens/session_visual_simulation.dart';
import 'package:math_world/src/features/game_selection/screens/session_widgets.dart';
import 'package:math_world/src/features/game_selection/screens/session_workshop_screen.dart';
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
    await store.switchLearner('visual-${++learner}');
    store.sessionProgress[2] = 1;
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SessionWorkshopScreen(
          sessionNumber: 2,
          activity: SessionActivity.simulate,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await flushProgressWrites(tester);
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text(label));
      await Future<void>.delayed(const Duration(milliseconds: 40));
    });
    await tester.pumpAndSettle();
    await flushProgressWrites(tester);
  }

  MultiplicationModelBoard board(WidgetTester tester) =>
      tester.widget<MultiplicationModelBoard>(
        find.byType(MultiplicationModelBoard).first,
      );

  testWidgets(
    'model chooser, factors, limits and reset update the same product',
    (tester) async {
      await open(tester);
      expect(board(tester).first, 2);
      expect(board(tester).second, 3);
      expect(board(tester).mode, MultiplicationModel.array);
      expect(
        tester.getCenter(find.text('MENU')).dx,
        lessThan(tester.getCenter(find.text('ROW / COLUMN')).dx),
      );
      expect(
        tester.getCenter(find.text('INFO')).dx,
        greaterThan(tester.getCenter(find.text('ROW / COLUMN')).dx),
      );
      await tap(tester, 'INCREASE');
      expect(board(tester).first, 3);
      await tap(tester, 'COLUMNS');
      await tap(tester, 'INCREASE');
      expect(board(tester).first, 3);
      expect(board(tester).second, 4);
      await tap(tester, 'ROW / COLUMN');
      expect(find.text('CHOOSE SIMULATION'), findsOneWidget);
      await tap(tester, 'LINE');
      expect(board(tester).mode, MultiplicationModel.line);
      expect(
        find.textContaining('Start at 0. Make 4 equal jumps of 3.'),
        findsOneWidget,
      );
      await tap(tester, 'LINE');
      await tap(tester, 'GROUPING');
      expect(board(tester).mode, MultiplicationModel.grouping);
      expect(
        find.textContaining('4 equal groups with 3 objects'),
        findsOneWidget,
      );
      for (var i = 0; i < 5; i++) {
        await tap(tester, 'INCREASE');
      }
      expect(board(tester).second, 9);
      expect(
        tester
            .widget<SessionReferenceButton>(
              find.widgetWithText(SessionReferenceButton, 'INCREASE'),
            )
            .onPressed,
        isNull,
      );
      await tap(tester, 'RESET');
      expect(board(tester).first, 2);
      expect(board(tester).second, 3);
      await tap(tester, 'DECREASE');
      expect(board(tester).first, 1);
      expect(
        tester
            .widget<SessionReferenceButton>(
              find.widgetWithText(SessionReferenceButton, 'DECREASE'),
            )
            .onPressed,
        isNull,
      );
      await tap(tester, 'PREVIOUS');
      expect(board(tester).mode, MultiplicationModel.line);
      await tap(tester, 'LINE');
      await tap(tester, 'BACK');
      expect(board(tester).mode, MultiplicationModel.line);
      await tester.pumpWidget(const SizedBox());
      await flushProgressWrites(tester);
    },
  );

  testWidgets(
    'Info explains the active model in each language on a small phone',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await open(tester);
      await tap(tester, 'INFO');
      expect(find.text('INFORMATION'), findsOneWidget);
      expect(find.text('HOW TO USE'), findsOneWidget);
      await tap(tester, 'ENG');
      expect(find.text('PAANO GAMITIN'), findsOneWidget);
      await tap(tester, 'FIL');
      expect(find.text('HOW TO USE\nPAANO GAMITIN'), findsOneWidget);
      await tap(tester, 'BACK\nBUMALIK');
      expect(find.text('GABAY'), findsNothing);
      expect(find.text('INFO\nGABAY'), findsOneWidget);
      await tap(tester, 'ROW / COLUMN\nHANAY / KOLUM');
      await tap(tester, 'GROUPING\nPAGPAPANGKAT');
      expect(board(tester).mode, MultiplicationModel.grouping);
      await tap(tester, 'HINT\nPAHIWATIG');
      expect(
        find.textContaining('There are 3 equal groups with 2 objects'),
        findsWidgets,
      );
      await tap(tester, 'BACK\nBUMALIK');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await flushProgressWrites(tester);
    },
  );

  testWidgets(
    'Simulate retains model choices without changing the Learn draft',
    (tester) async {
      final problems = SessionProblemBank.learn(
        2,
      ).map((item) => item.toJson()).toList();
      store.sessionDrafts['2:learn:workshop'] = {
        'page': 1,
        'learnSerial': 1,
        'learnCounts': {'0': 3},
        'learnProblems': problems,
        'visualIntro': true,
        'visualModel': MultiplicationModel.grouping.index,
        'modelFirst': 4,
        'modelSecond': 3,
      };
      final originalLearn = jsonEncode(store.sessionDrafts['2:learn:workshop']);
      await open(tester);
      expect(board(tester).first, 4);
      expect(board(tester).mode, MultiplicationModel.grouping);
      await tap(tester, 'INCREASE');
      final id = store.learner;
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await store.switchLearner('visual-other');
        await store.switchLearner(id);
      });
      await open(tester);
      expect(board(tester).first, 5);
      expect(board(tester).mode, MultiplicationModel.grouping);
      expect(
        jsonEncode(store.sessionDrafts['2:learn:workshop']),
        originalLearn,
      );
      expect(
        (store.sessionDrafts['2:simulate:workshop'] as Map)['modelFirst'],
        5,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        const MaterialApp(
          home: SessionWorkshopScreen(
            sessionNumber: 2,
            activity: SessionActivity.learn,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(MultiplicationModelBoard), findsNWidgets(2));
      expect(find.text('VISUAL MODELS'), findsNothing);
      expect(find.text('ROW / COLUMN LESSON'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.textContaining('PAGE 2 / 4'), findsOneWidget);
      await tap(tester, 'PRACTICE');
      expect(
        (store.sessionDrafts['2:learn:workshop'] as Map)['learnProblems'],
        problems,
      );
      expect(
        tester
            .widgetList<ProductDisplay>(find.byType(ProductDisplay))
            .last
            .item
            .toJson(),
        problems[1],
      );
      await tester.pumpWidget(const SizedBox());
      await flushProgressWrites(tester);
    },
  );

  testWidgets('completed simulation returns to the session and unlocks Play', (
    tester,
  ) async {
    store.sessionProgress[2] = 3;
    await tester.pumpWidget(
      const MaterialApp(home: SessionMenuScreen(sessionNumber: 2)),
    );
    await tester.pumpAndSettle();
    await tap(tester, 'SIMULATE');
    await tap(tester, 'INCREASE');
    await tap(tester, 'GO BACK TO SESSION');
    expect(find.byType(SessionMenuScreen), findsOneWidget);
    expect(store.sessionProgressFor(2), 4);
    expect(store.sessionRecords.single['sector'], 'simulate');
    expect(store.sessionRecords.single['simulation'], {
      'model': 'array',
      'first': 3,
      'second': 3,
      'product': 9,
    });
    await tester.pumpWidget(const SizedBox());
    await flushProgressWrites(tester);
  });
}
