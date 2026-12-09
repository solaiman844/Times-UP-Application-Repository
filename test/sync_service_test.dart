import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:math_world/src/core/services/sync_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const userId = 'a1111111-1111-4111-8111-111111111111';
  late SharedPreferences prefs;
  late SupabaseClient client;
  late SyncService sync;
  late List<http.Request> requests;
  late Future<http.Response> Function(http.Request) respond;
  var online = true;

  Map<String, dynamic> snapshot(String learner, {int stars = 2}) => {
    'learner_id': learner,
    'device_updated_at': '2026-11-05T01:00:00Z',
    'student_profile': {
      'display_name': 'Test pupil',
      'student_info': {'gender': 'boy'},
    },
    'progress': {'stars': stars},
    'achievements': [
      {'achievement_key': 'first_steps', 'unlocked': true},
    ],
    'sessions': [
      {
        'session_key': 'learner-backup:v1',
        'record': {'attempts': []},
      },
    ],
    'mistakes': [
      {'mistake_key': 'answer-1', 'given_answer': 5},
    ],
  };

  http.Response accepted(http.Request request) => http.Response(
    request.body,
    200,
    request: request,
    headers: {'content-type': 'application/json'},
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    requests = [];
    online = true;
    respond = (request) async => accepted(request);
    client = SupabaseClient(
      'https://sync-test.supabase.co',
      'sb_publishable_test',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        if (request.url.path == '/auth/v1/signup') {
          final claims = base64Url
              .encode(
                utf8.encode(
                  jsonEncode({
                    'sub': userId,
                    'exp':
                        DateTime.now()
                            .add(const Duration(hours: 1))
                            .millisecondsSinceEpoch ~/
                        1000,
                  }),
                ),
              )
              .replaceAll('=', '');
          return http.Response(
            jsonEncode({
              'access_token': 'eyJhbGciOiJIUzI1NiJ9.$claims.signature',
              'refresh_token': 'test-refresh',
              'token_type': 'bearer',
              'expires_in': 3600,
              'user': {
                'id': userId,
                'aud': 'authenticated',
                'role': 'authenticated',
                'created_at': '2026-11-05T01:00:00Z',
                'is_anonymous': true,
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        requests.add(request);
        return respond(request);
      }),
    );
    sync = SyncService.forTesting(
      client: client,
      preferences: prefs,
      isOnline: () async => online,
    );
  });

  tearDown(() async {
    sync.dispose();
    await client.dispose();
  });

  test(
    'uploads all five tables under the authenticated student, then acknowledges',
    () async {
      await sync.enqueue(snapshot('pupil-1'));
      expect(await sync.syncPending(), SyncResult.synced);
      expect(requests.map((request) => request.url.path), [
        '/rest/v1/student_progress',
        '/rest/v1/student_profiles',
        '/rest/v1/student_achievements',
        '/rest/v1/student_sessions',
        '/rest/v1/student_mistakes',
      ]);
      for (final request in requests) {
        final rows = jsonDecode(request.body) as List;
        expect(rows.single['user_id'], userId);
        expect(rows.single['learner_id'], 'pupil-1');
        expect(request.url.queryParameters['select'], contains('user_id'));
        expect(request.headers['authorization'], startsWith('Bearer '));
      }
      expect(prefs.getString('sync:pending:pupil-1'), isNull);
      expect(prefs.getStringList('sync:pending-learners'), isEmpty);
      expect(prefs.getString('sync:last-synced-at'), isNotNull);
      expect(sync.lastSyncedLearners, ['pupil-1']);
      expect(sync.state, SyncState.synced);
    },
  );

  test(
    'profile failure keeps complete snapshot queued and retry uploads everything',
    () async {
      var failProfile = true;
      respond = (request) async {
        if (failProfile && request.url.path.endsWith('student_profiles')) {
          return http.Response(
            jsonEncode({
              'code': '42501',
              'message': 'new row violates row-level security policy',
            }),
            403,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }
        return accepted(request);
      };
      await sync.enqueue(snapshot('pupil-1'));
      expect(await sync.syncPending(), SyncResult.failed);
      expect(sync.state, SyncState.error);
      expect(sync.lastError, contains('permissions'));
      expect(sync.lastSyncedAt, isNull);
      expect(prefs.getString('sync:pending:pupil-1'), isNotNull);
      failProfile = false;
      expect(await sync.syncPending(), SyncResult.synced);
      expect(sync.lastError, isNull);
      expect(prefs.getString('sync:pending:pupil-1'), isNull);
    },
  );

  test('concurrent learner saves do not lose the queue index', () async {
    await Future.wait([
      sync.enqueue(snapshot('one')),
      sync.enqueue(snapshot('two')),
    ]);
    expect(prefs.getStringList('sync:pending-learners'), ['one', 'two']);
    expect(await sync.syncPending(), SyncResult.synced);
    expect(sync.lastSyncedLearners, ['one', 'two']);
  });

  test(
    'a newer snapshot during upload is drained before reporting success',
    () async {
      final started = Completer<void>();
      final release = Completer<void>();
      var first = true;
      respond = (request) async {
        if (first) {
          first = false;
          started.complete();
          await release.future;
        }
        return accepted(request);
      };
      await sync.enqueue(snapshot('pupil-1', stars: 1));
      final upload = sync.syncPending();
      await started.future;
      await sync.enqueue(snapshot('pupil-1', stars: 9));
      // Repeated button presses share the operation and cannot race uploads.
      expect(identical(sync.syncPending(), upload), isTrue);
      release.complete();
      expect(await upload, SyncResult.synced);
      final progressRequests = requests.where(
        (r) => r.url.path.endsWith('student_progress'),
      );
      expect(
        progressRequests.map(
          (r) => (jsonDecode(r.body) as List).single['stars'],
        ),
        [1, 9],
      );
      expect(prefs.getString('sync:pending:pupil-1'), isNull);
    },
  );

  test(
    'large histories upload in batches and short responses are not acknowledged',
    () async {
      final data = snapshot('pupil-1');
      data['sessions'] = List.generate(
        251,
        (i) => {'session_key': 'record:$i', 'record': {}},
      );
      await sync.enqueue(data);
      expect(await sync.syncPending(), SyncResult.synced);
      expect(
        requests
            .where((r) => r.url.path.endsWith('student_sessions'))
            .map((r) => (jsonDecode(r.body) as List).length),
        [100, 100, 51],
      );
      respond = (request) async => http.Response('[]', 200, request: request);
      await sync.enqueue(snapshot('pupil-1'));
      expect(await sync.syncPending(), SyncResult.failed);
      expect(prefs.getString('sync:pending:pupil-1'), isNotNull);
    },
  );

  test(
    'offline sync keeps data queued; an empty queue does not claim cloud success',
    () async {
      expect(await sync.syncPending(), SyncResult.nothingPending);
      expect(sync.lastSyncedAt, isNull);
      expect(sync.state, isNot(SyncState.synced));
      online = false;
      await sync.enqueue(snapshot('pupil-1'));
      expect(await sync.syncPending(), SyncResult.offline);
      expect(requests, isEmpty);
      expect(prefs.getString('sync:pending:pupil-1'), isNotNull);
      online = true;
      expect(await sync.syncPending(), SyncResult.synced);
    },
  );
}
