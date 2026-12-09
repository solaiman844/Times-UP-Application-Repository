import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:math_world/src/core/services/graphics_settings.dart';
import 'package:math_world/src/core/services/learner_backup.dart';
import 'package:math_world/src/core/services/storage_service.dart';
import 'package:math_world/src/features/settings/screens/settings_screen.dart';
import 'package:math_world/src/features/settings/screens/data_transfer_screen.dart';
import 'package:math_world/src/features/profile/screens/mistake_review_screen.dart';
import 'package:math_world/src/shared/widgets/game_button.dart';

void main() {
  Finder button(String title) => find.byWidgetPredicate(
    (widget) => widget is GameMenuButton && widget.title == title,
  );
  TestWidgetsFlutterBinding.ensureInitialized();
  final store = LearningStore.instance;
  late String sample;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({
      'soundEffects': false,
      'graphicsQuality': 'Low',
    });
    GraphicsSettings.quality.value = 'Low';
    await store.initialize();
    sample = File('docs/import-example.json').readAsStringSync();
  });

  test(
    'documented backup imports idempotently and queues inactive learners',
    () async {
      await store.switchLearner('Transfer-Test');
      final backup = LearnerBackup.parse(sample);
      await store.importBackup(backup);
      await store.importBackup(backup);
      expect(store.learner, 'Transfer-Test');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('sync:pending:Demo-Student'), isNotNull);
      await store.switchLearner('Demo-Student');
      expect(store.studentName, 'Demo Student');
      expect(store.attempts, hasLength(1));
      expect(store.sessionRecords, hasLength(1));
      expect(store.responses, hasLength(3));
      expect(store.responses.where((r) => !r.correct), hasLength(2));
      store.highestUnlocked = 3;
      await store.saveSessionDraft('keep-local', {'page': 1});
      await store.importBackup(backup);
      expect(store.highestUnlocked, 3);
      expect(store.sessionDrafts['keep-local'], {'page': 1});
      final exported = LearnerBackup.parse(await store.exportBackup());
      expect(exported.recordCount, 1);
      final queued =
          jsonDecode(prefs.getString('sync:pending:Demo-Student')!) as Map;
      expect(queued['progress']['total_attempts'], 3);
      expect(queued['progress']['correct_answers'], 1);
      final full = (queued['sessions'] as List).singleWhere(
        (s) => s['session_key'] == 'learner-backup:v1',
      );
      expect(LearnerBackup.parse(jsonEncode(full['record'])).answerCount, 1);
    },
  );

  test('invalid session answers are rejected before changing saved data', () {
    final root = jsonDecode(sample) as Map;
    root['data']['sessionRecords'][0]['answers'][0]['correct'] = 'false';
    expect(() => LearnerBackup.parse(jsonEncode(root)), throwsFormatException);
    expect(
      () => LearnerBackup.parse('{"format":"other"}'),
      throwsFormatException,
    );
  });

  test(
    'curriculum expected answers and group copies keep their meaning',
    () async {
      await store.switchLearner('Special-Questions');
      final record = <String, dynamic>{
        'id': 'missing-digit',
        'session': 6,
        'sector': 'play',
        'date': '2026-11-05T08:00:00Z',
        'answers': [
          {
            'item': 4,
            'a': 558,
            'b': 15,
            'answer': 7,
            'expected': 5,
            'correct': false,
          },
        ],
      };
      await store.saveSessionRecord(record);
      await store.saveSessionRecord({
        ...record,
        'id': 'member-copy',
        'scope': 'group-member',
      });
      expect(store.responses, hasLength(1));
      expect(store.responses.single.expected, 5);
    },
  );

  testWidgets('settings apply graphics and open About with menu styling', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(button('HIGH'), 300);
    await tester.ensureVisible(button('HIGH'));
    await tester.pumpAndSettle();
    await tester.tap(button('HIGH'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(GraphicsSettings.quality.value, 'High');
    expect(
      (await SharedPreferences.getInstance()).getString('graphicsQuality'),
      'High',
    );
    GraphicsSettings.quality.value = 'Low';
    await tester.scrollUntilVisible(button('ABOUT THE GAME'), 300);
    await tester.ensureVisible(button('ABOUT THE GAME'));
    await tester.pumpAndSettle();
    await tester.tap(button('ABOUT THE GAME'));
    await tester.pumpAndSettle();
    expect(find.text('Times UP Multiplication'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('paste validation previews learner before importing', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: DataTransferScreen()));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byType(TextField),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byType(TextField), sample);
    tester.testTextInput.hide();
    await tester.scrollUntilVisible(
      button('VALIDATE DATA'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(button('VALIDATE DATA'));
    await tester.pumpAndSettle();
    await tester.tap(button('VALIDATE DATA'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Learner: Demo-Student'), findsOneWidget);
    expect(store.learner, 'Special-Questions');
    expect(find.text('MERGE IMPORTED DATA'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('review uses missing digit answer rather than whole product', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: MistakeReviewScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Correct: 5'), findsOneWidget);
    expect(find.textContaining('5_8'), findsOneWidget);
    expect(find.text('REOPEN ACTIVITY'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
