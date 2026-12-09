import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:math_world/src/features/teacher_desktop/data/teacher_cloud.dart';
import 'package:math_world/src/features/teacher_desktop/data/teacher_roster_service.dart';
import 'package:math_world/src/features/teacher_desktop/data/teacher_snapshot.dart';

void main() {
  const teacher = 'a1111111-1111-4111-8111-111111111111';
  late SupabaseClient client;
  final requests = <http.Request>[];
  bool approved = true, failDetails = false;
  setUp(() async {
    approved = true;
    failDetails = false;
    requests.clear();
    client = SupabaseClient(
      'https://teacher-test.supabase.co',
      'sb_publishable_test',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        dynamic data;
        if (request.url.path == '/auth/v1/token') {
          final claims = base64Url
              .encode(
                utf8.encode(
                  jsonEncode({
                    'sub': teacher,
                    'exp':
                        DateTime.now()
                            .add(const Duration(hours: 1))
                            .millisecondsSinceEpoch ~/
                        1000,
                  }),
                ),
              )
              .replaceAll('=', '');
          data = {
            'access_token': 'eyJhbGciOiJIUzI1NiJ9.$claims.signature',
            'refresh_token': 'test',
            'token_type': 'bearer',
            'expires_in': 3600,
            'user': {
              'id': teacher,
              'aud': 'authenticated',
              'role': 'authenticated',
              'created_at': '2026-11-07T00:00:00Z',
              'email': 'teacher@example.test',
            },
          };
        } else {
          requests.add(request);
          final table = request.url.path.split('/').last;
          if (table == 'teacher_profiles') data = {'is_approved': approved};
          if (table == 'teacher_dashboard_students') {
            final offset = int.parse(
              request.url.queryParameters['offset'] ?? '0',
            );
            data = offset == 0
                ? List.generate(
                    200,
                    (i) => {
                      'student_user_id': 'student-$i',
                      'learner_id': 'pupil-$i',
                      'teacher_user_id': teacher,
                    },
                  )
                : [
                    {
                      'student_user_id': 'student-200',
                      'learner_id': 'pupil-200',
                      'teacher_user_id': teacher,
                    },
                  ];
          }
          if (table == 'student_sessions') {
            if (failDetails) {
              return http.Response(
                jsonEncode({'message': 'network failed', 'code': 'TEST'}),
                500,
                request: request,
                headers: {'content-type': 'application/json'},
              );
            }
            data = [
              {
                'user_id': 'student-200',
                'learner_id': 'pupil-200',
                'record': {
                  'format': 'mathlab-backup',
                  'version': 1,
                  'learner': 'pupil-200',
                  'data': {},
                },
              },
            ];
          }
        }
        return http.Response(
          jsonEncode(data),
          200,
          request: request,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    await client.auth.signInWithPassword(
      email: 'teacher@example.test',
      password: 'test-password',
    );
  });
  tearDown(() async {
    await client.dispose();
  });
  test(
    'downloads every roster page and matches full backups by both student IDs',
    () async {
      final result = await TeacherCloud(
        client,
        'https://teacher-test.supabase.co',
      ).download(teacher);
      expect(result.students, hasLength(201));
      expect(result.backups.keys.single, 'student-200/pupil-200');
      expect(
        requests.where(
          (r) => r.url.path.endsWith('teacher_dashboard_students'),
        ),
        hasLength(2),
      );
      expect(requests.every((r) => r.method == 'GET'), isTrue);
    },
  );
  test('teacher removal calls the protected roster RPC', () async {
    final report = TeacherLearnerReport({
      'student_user_id': 'b2222222-2222-4222-8222-222222222222',
      'learner_id': 'pupil-8',
      'display_name': 'Pupil Eight',
    }, null);
    await TeacherRosterService(client, teacher).remove(report);
    final request = requests.singleWhere(
      (item) =>
          item.url.path.endsWith('/rpc/remove_student_from_teacher_roster'),
    );
    expect(request.method, 'POST');
    expect(jsonDecode(request.body), {
      'p_student_user_id': 'b2222222-2222-4222-8222-222222222222',
      'p_learner_id': 'pupil-8',
    });
  });
  test('unapproved teacher cannot request the roster', () async {
    approved = false;
    await expectLater(
      TeacherCloud(
        client,
        'https://teacher-test.supabase.co',
      ).download(teacher),
      throwsA(isA<TeacherAccessDenied>()),
    );
    expect(requests, hasLength(1));
  });
  test(
    'a failed details download does not return a partial successful snapshot',
    () async {
      failDetails = true;
      await expectLater(
        TeacherCloud(
          client,
          'https://teacher-test.supabase.co',
        ).download(teacher),
        throwsA(isA<PostgrestException>()),
      );
    },
  );
}
