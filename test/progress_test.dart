import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:math_world/src/core/services/storage_service.dart';
import 'package:math_world/src/core/services/export_service.dart';
import 'package:math_world/src/core/services/sync_service.dart';
import 'package:math_world/src/core/services/learner_backup.dart';
import 'package:math_world/src/shared/models/question.dart';
import 'package:math_world/src/shared/models/student_progress.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final store = LearningStore.instance;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await store.initialize();
  });
  Attempt attempt(
    Question q, {
    bool correct = true,
    bool hinted = false,
    String mode = 'practice',
    String session = 'session',
  }) => Attempt(
    question: q,
    given: correct ? q.answer : 0,
    seconds: 3.5,
    mode: mode,
    session: session,
    date: DateTime.now(),
    hinted: hinted,
  );
  test(
    'Both sets required; hints do not grant mastery; unlock persists',
    () async {
      await store.switchLearner('mastery');
      for (int i = 0; i < 10; i++) {
        await store.record(attempt(const Question(2, 3)));
        await store.record(attempt(const Question(7, 8), hinted: true));
      }
      expect(store.unlocked(2), false);
      for (int i = 0; i < 8; i++) {
        await store.record(attempt(const Question(7, 8)));
      }
      expect(store.unlocked(2), true);
      for (int i = 0; i < 10; i++) {
        await store.record(attempt(const Question(7, 8), correct: false));
      }
      expect(store.unlocked(2), true);
      await store.switchLearner('different');
      expect(store.attempts, isEmpty);
      expect(store.unlocked(2), false);
      await store.switchLearner('mastery');
      expect(store.unlocked(2), true);
      expect(store.attempts.length, 38);
    },
  );
  test('Weak facts retire after successful spaced encounters', () async {
    await store.switchLearner('weak');
    const q = Question(6, 7);
    await store.record(attempt(q, correct: false));
    expect(store.weakFacts.single.fact, q.fact);
    final prefs = await SharedPreferences.getInstance();
    final pending = jsonDecode(prefs.getString('sync:pending:weak')!) as Map;
    expect((pending['mistakes'] as List), hasLength(1));
    expect((pending['mistakes'] as List).single['session_key'], 'session');
    expect(await SyncService.instance.syncPending(), SyncResult.notConfigured);
    await store.record(attempt(q));
    expect(store.weakFacts, hasLength(1));
    await store.record(attempt(q));
    expect(store.weakFacts, isEmpty);
    expect(store.streak, 1);
  });
  test(
    'Only completed assessments appear; data survives learner switching',
    () async {
      await store.switchLearner('assess');
      await store.record(
        attempt(const Question(3, 4), mode: 'pretest', session: 'test1'),
      );
      expect(store.assessment('pretest'), isEmpty);
      await store.complete('test1');
      expect(store.assessment('pretest'), hasLength(1));
      await store.switchLearner('blank');
      await store.switchLearner('assess');
      expect(store.assessment('pretest'), hasLength(1));
      expect(
        ExportService.csv(store),
        contains('"assess","test1","pretest","true"'),
      );
      expect(ExportService.cell('=SUM(A1)'), '"\'=SUM(A1)"');
      expect(ExportService.cell('a"b'), '"a""b"');
    },
  );

  test(
    'manual sync preserves student identities and uploads curriculum answers with their real expected values',
    () async {
      await store.switchLearner('named-one');
      await store.saveStudentProfile(name: 'Ana', gender: 'girl');
      await store.record(attempt(const Question(3, 4)));
      await store.saveSessionRecord({
        'id': 'partial-product',
        'session': 1,
        'sector': 'practice',
        'date': '2026-11-05T01:00:00Z',
        'answers': [
          {
            'a': 12,
            'b': 24,
            'prompt': 'What is the ones digit?',
            'expected': 8,
            'answer': 8,
            'correct': true,
          },
        ],
      });
      final backup = LearnerBackup.parse(await store.exportBackup());
      expect(backup.data['studentProfile'], {'name': 'Ana', 'gender': 'girl'});
      await store.switchLearner('named-two');
      expect(store.studentName, isEmpty);
      await store.saveStudentProfile(name: 'Ben', gender: 'boy');
      expect(await store.syncAllLearners(), SyncResult.notConfigured);
      expect(store.learner, 'named-two');
      expect(store.studentName, 'Ben');
      final prefs = await SharedPreferences.getInstance();
      final first =
          jsonDecode(prefs.getString('sync:pending:named-one')!) as Map;
      final second =
          jsonDecode(prefs.getString('sync:pending:named-two')!) as Map;
      expect(first['student_profile']['display_name'], 'Ana');
      expect(second['student_profile']['display_name'], 'Ben');
      final answers = (first['sessions'] as List)
          .where((row) => row['record']['kind'] == 'answer')
          .toList();
      expect(answers, hasLength(2));
      expect(answers.last['record']['correct_answer'], 8);
      expect(first['progress']['total_attempts'], 2);
      final cloudBackup = (first['sessions'] as List).first['record'];
      expect(
        LearnerBackup.parse(
          jsonEncode(cloudBackup),
        ).data['studentProfile']['name'],
        'Ana',
      );
      await store.switchLearner('named-one');
      expect(store.studentName, 'Ana');
    },
  );
}
