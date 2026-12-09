import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:math_world/src/features/teacher_desktop/data/teacher_cache.dart';
import 'package:math_world/src/features/teacher_desktop/data/teacher_cloud.dart';
import 'package:math_world/src/features/teacher_desktop/data/teacher_snapshot.dart';
import 'package:math_world/src/features/teacher_desktop/data/teacher_student_export.dart';
import 'package:math_world/src/features/teacher_desktop/data/teacher_sync_controller.dart';
import 'package:math_world/src/core/services/learner_backup.dart';

const project = 'https://school.supabase.co';
TeacherSnapshot sample(DateTime at, {String teacher = 'teacher-a'}) =>
    TeacherSnapshot(
      teacherId: teacher,
      project: project,
      syncedAt: at,
      students: [
        {
          'student_user_id': 'student-a',
          'learner_id': 'pupil-1',
          'display_name': 'Test pupil',
          'total_attempts': 99,
          'correct_answers': 50,
        },
      ],
      backups: {
        'student-a/pupil-1': {
          'format': 'mathlab-backup',
          'version': 1,
          'learner': 'pupil-1',
          'data': {
            'studentProfile': {'name': 'Test pupil', 'gender': 'girl'},
            'attempts': [
              {
                'a': 2,
                'b': 3,
                'level': 1,
                'given': 5,
                'seconds': 4.0,
                'mode': 'practice',
                'session': 'practice-1',
                'date': '2026-11-07T00:00:00Z',
                'hinted': false,
              },
            ],
            'completed': <String>[],
            'highestUnlocked': 1,
            'adventureHighestUnlocked': 1,
            'sessionProgress': {'1': 2},
            'adventureStars': <String, int>{},
            'sessionDrafts': <String, dynamic>{},
            'sessionRecords': [
              {
                'id': 'play-1',
                'session': 6,
                'sector': 'play',
                'answers': [
                  {
                    'a': 558,
                    'b': 15,
                    'expected': 5,
                    'answer': 5,
                    'correct': true,
                    'hinted': false,
                  },
                ],
              },
              {
                'id': 'member-copy',
                'session': 6,
                'scope': 'group-member',
                'answers': [
                  {'expected': 5, 'answer': 5, 'correct': true},
                ],
              },
              {
                'id': 'exit',
                'session': 7,
                'sector': 'individual-exit',
                'answer': 0,
                'correct': false,
              },
            ],
          },
        },
      },
    );

class FailingCache extends TeacherCache {
  FailingCache(
    super.directory, {
    required super.teacherId,
    required super.project,
  });
  @override
  Future<void> write(TeacherSnapshot snapshot) async {
    throw const FileSystemException('Disk full');
  }
}

void main() {
  late Directory temp;
  late TeacherCache cache;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('mathlab-teacher-test-');
    cache = TeacherCache(temp, teacherId: 'teacher-a', project: project);
  });
  tearDown(() async {
    await temp.delete(recursive: true);
  });

  test(
    'download is saved on disk and a reopened dashboard loads it offline',
    () async {
      final first = sample(DateTime.utc(2026, 11, 7, 3));
      final online = TeacherSyncController(
        cache: cache,
        download: () async => first,
      );
      await online.initialize(autoSync: false);
      await online.sync();
      expect(online.error, isNull);
      expect(await File('${temp.path}/snapshot.json').exists(), isTrue);
      online.dispose();
      final offline = TeacherSyncController(
        cache: cache,
        download: () async => throw const SocketException('offline'),
      );
      await offline.initialize(autoSync: false);
      expect(offline.snapshot!.reports.single.name, 'Test pupil');
      await offline.sync();
      expect(offline.snapshot!.syncedAt, first.syncedAt);
      expect(offline.lastAttemptFailed, isTrue);
      expect(offline.history, hasLength(2));
      expect(offline.history.first['success'], isFalse);
      offline.dispose();
    },
  );

  test('a failed local save does not advance Last successful sync', () async {
    final previous = sample(DateTime.utc(2026, 11, 6));
    await cache.write(previous);
    final sync = TeacherSyncController(
      cache: FailingCache(temp, teacherId: 'teacher-a', project: project),
      download: () async => sample(DateTime.utc(2026, 11, 7)),
    );
    await sync.initialize(autoSync: false);
    await sync.sync();
    expect(sync.snapshot!.syncedAt, previous.syncedAt);
    expect((await cache.read())!.syncedAt, previous.syncedAt);
    expect(sync.lastAttemptFailed, isTrue);
    sync.dispose();
  });

  test('overlapping automatic and manual syncs download once', () async {
    final pending = Completer<TeacherSnapshot>();
    var calls = 0;
    final sync = TeacherSyncController(
      cache: cache,
      download: () {
        calls++;
        return pending.future;
      },
    );
    final a = sync.sync();
    final b = sync.sync();
    pending.complete(sample(DateTime.utc(2026, 11, 7)));
    await Future.wait([a, b]);
    expect(calls, 1);
    expect(sync.history, hasLength(1));
    sync.dispose();
  });

  test(
    'student notifications ignore repeat uploads and keep read state',
    () async {
      var next = sample(DateTime.utc(2026, 11, 20));
      final sync = TeacherSyncController(
        cache: cache,
        download: () async => next,
      );
      await sync.initialize(autoSync: false);
      await sync.sync();
      expect(sync.unreadCount, 0);
      expect(sync.connectionLabel, 'Online');

      next = sample(DateTime.utc(2026, 11, 20, 1));
      next.backups['student-a/pupil-1']!['exportedAt'] = 'new timestamp';
      next.students.first['student_updated_at'] = 'new upload';
      await sync.sync();
      expect(sync.unreadCount, 0);

      next = sample(DateTime.utc(2026, 11, 20, 2));
      final data = next.backups['student-a/pupil-1']!['data'] as Map;
      (data['sessionProgress'] as Map)['1'] = 3;
      await sync.sync();
      expect(sync.notifications.single['message'], 'Learning progress updated');
      expect(sync.unreadCount, 1);
      await sync.sync();
      expect(sync.notifications, hasLength(1));
      await sync.markNotificationRead(sync.notifications.single);
      expect(sync.unreadCount, 0);
      sync.dispose();

      final reopened = TeacherSyncController(
        cache: cache,
        download: () async => next,
      );
      await reopened.initialize(autoSync: false);
      await reopened.initialize(autoSync: false);
      expect(reopened.notifications, hasLength(1));
      expect(reopened.unreadCount, 0);
      reopened.dispose();
    },
  );

  test(
    'offline sync creates no notifications and recovery restores online',
    () async {
      var offline = true;
      final sync = TeacherSyncController(
        cache: cache,
        download: () async {
          if (offline) throw const SocketException('offline');
          return sample(DateTime.utc(2026, 11, 20));
        },
      );
      await sync.initialize(autoSync: false);
      await sync.sync();
      expect(sync.connectionLabel, 'Offline');
      expect(sync.notifications, isEmpty);
      offline = false;
      await sync.sync();
      expect(sync.connectionLabel, 'Online');
      sync.dispose();
    },
  );

  test('cache cannot be read or overwritten by another teacher', () async {
    await cache.write(sample(DateTime.utc(2026, 11, 7)));
    final other = TeacherCache(temp, teacherId: 'teacher-b', project: project);
    await expectLater(other.read(), throwsFormatException);
    await expectLater(
      other.write(sample(DateTime.utc(2026, 11, 7))),
      throwsStateError,
    );
  });

  test(
    'corrupt current cache recovers the previous successful snapshot',
    () async {
      final old = sample(DateTime.utc(2026, 11, 6));
      await cache.write(old);
      await cache.write(sample(DateTime.utc(2026, 11, 7)));
      await File('${temp.path}/snapshot.json').writeAsString('incomplete json');
      expect((await cache.read())!.syncedAt, old.syncedAt);
    },
  );

  test('reports retain missing-digit scoring and exclude group copies', () {
    final report = sample(DateTime.utc(2026, 11, 7)).reports.single;
    expect(report.hasDetails, isTrue);
    expect(report.total, 3);
    expect(report.correct, 1);
    expect(
      report.responses.where((r) => r.expected == 5).single.correct,
      isTrue,
    );
    expect(report.completedActivities, 2);
    final missing = TeacherLearnerReport({
      'learner_id': 'old',
      'total_attempts': 9,
      'correct_answers': 4,
    }, null);
    expect(missing.hasDetails, isFalse);
    expect(missing.total, 9);
  });

  test('session graphs use real session answers and completion', () {
    final report = sample(DateTime.utc(2026, 11, 7)).reports.single;
    final session6 = report.sessionStats(6);
    expect(session6.answers, 1);
    expect(session6.correct, 1);
    expect(session6.accuracy, 1);
    expect(report.sessionStats(1).completed, 2);
    expect(report.sessionStats(1).accuracy, isNull);
    expect(report.sessionStats(7).accuracy, 0);
  });

  test('level graph uses only leveled practice answers', () {
    final report = sample(DateTime.utc(2026, 11, 7)).reports.single;
    final level1 = report.levelStats(1);
    expect(level1.answers, 1);
    expect(level1.correct, 0);
    expect(level1.accuracy, 0);
    expect(report.levelStats(2).answers, 0);
    expect(report.levelStats(2).accuracy, isNull);
  });

  test(
    'teacher export creates a backup accepted by the new-phone import',
    () async {
      final report = sample(DateTime.utc(2026, 11, 7)).reports.single;
      final file = await TeacherStudentExport.save(report, temp);
      expect(await file.exists(), isTrue);
      final parsed = LearnerBackup.parse(await file.readAsString());
      expect(parsed.learner, 'pupil-1');
      expect(parsed.recordCount, 3);
    },
  );

  test('known revoked approval hides the cached classroom', () async {
    await cache.write(sample(DateTime.utc(2026, 11, 7)));
    final sync = TeacherSyncController(
      cache: cache,
      download: () async => throw const TeacherAccessDenied(),
    );
    await sync.initialize(autoSync: false);
    await sync.sync();
    expect(sync.snapshot, isNull);
    expect(sync.error, contains('approval'));
    sync.dispose();
  });

  test('cache JSON round trip retains the matching project and identity', () {
    final snapshot = sample(DateTime.utc(2026, 11, 7));
    final decoded = TeacherSnapshot.fromJson(
      Map<String, dynamic>.from(
        jsonDecode(jsonEncode(snapshot.toJson())) as Map,
      ),
    );
    expect(decoded.project, project);
    expect(decoded.teacherId, 'teacher-a');
    expect(decoded.reports.single.total, 3);
  });
}
