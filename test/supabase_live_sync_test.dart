import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:math_world/src/core/services/sync_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Opt in explicitly: this creates a clearly labelled synthetic student in the
// configured project, then reads every table back through authenticated RLS.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'live student upload is readable from all five Supabase tables',
    () async {
      final previousOverride = HttpOverrides.current;
      HttpOverrides.global = null;
      final config =
          jsonDecode(await rootBundle.loadString('config/supabase.public.json'))
              as Map;
      final url = config['SUPABASE_URL'] as String;
      final key = config['SUPABASE_ANON_KEY'] as String;
      final network = http.Client();
      SupabaseClient? client;
      SyncService? sync;
      try {
        final settingsResponse = await network
            .get(Uri.parse('$url/auth/v1/settings'), headers: {'apikey': key})
            .timeout(const Duration(seconds: 20));
        final settings = jsonDecode(settingsResponse.body) as Map;
        expect(
          settings['external']['anonymous_users'],
          isTrue,
          reason:
              'Enable and save Anonymous Sign-ins in project ${Uri.parse(url).host}.',
        );
        SharedPreferences.setMockInitialValues({});
        client = SupabaseClient(
          url,
          key,
          authOptions: const AuthClientOptions(autoRefreshToken: false),
          httpClient: network,
        );
        sync = SyncService.forTesting(
          client: client,
          preferences: await SharedPreferences.getInstance(),
          isOnline: () async => true,
        );
        final now = DateTime.now().toUtc().toIso8601String();
        await sync.enqueue({
          'learner_id': 'sync-check',
          'device_updated_at': now,
          'student_profile': {
            'display_name': 'Sync check (test data)',
            'student_info': {'purpose': 'integration-test'},
          },
          'progress': {
            'stars': 1,
            'streak': 1,
            'total_attempts': 2,
            'correct_answers': 1,
            'highest_unlocked': 1,
            'adventure_highest_unlocked': 1,
            'completed_sessions': ['sync-check'],
            'session_progress': {'1': 1},
            'adventure_stars': {},
            'status': {'accuracy': 0.5},
          },
          'achievements': [
            {
              'achievement_key': 'first_steps',
              'unlocked': true,
              'device_updated_at': now,
            },
          ],
          'sessions': [
            {
              'session_key': 'answer:sync-check',
              'record': {
                'kind': 'answer',
                'prompt': '2 × 3',
                'given_answer': 5,
                'correct_answer': 6,
                'correct': false,
              },
              'device_updated_at': now,
            },
          ],
          'mistakes': [
            {
              'mistake_key': 'sync-check',
              'session_key': 'sync-check',
              'mode': 'practice',
              'level': 1,
              'factor_a': 2,
              'factor_b': 3,
              'correct_answer': 6,
              'given_answer': 5,
              'hinted': false,
              'seconds': 2.0,
              'occurred_at': now,
            },
          ],
        });
        expect(
          await sync.syncPending(),
          SyncResult.synced,
          reason: sync.lastError,
        );
        final userId = client.auth.currentUser!.id;
        for (final table in [
          'student_progress',
          'student_profiles',
          'student_achievements',
          'student_sessions',
          'student_mistakes',
        ]) {
          final rows = await client
              .from(table)
              .select()
              .eq('user_id', userId)
              .eq('learner_id', 'sync-check');
          expect(rows, hasLength(1), reason: table);
        }
        // A separate unauthenticated client must not read this student's rows.
        final other = SupabaseClient(
          url,
          key,
          authOptions: const AuthClientOptions(autoRefreshToken: false),
          httpClient: network,
        );
        try {
          final rows = await other
              .from('student_progress')
              .select()
              .eq('user_id', userId)
              .eq('learner_id', 'sync-check');
          expect(rows, isEmpty);
        } finally {
          await other.dispose();
        }
      } finally {
        sync?.dispose();
        await client?.dispose();
        network.close();
        HttpOverrides.global = previousOverride;
      }
    },
    skip: const bool.fromEnvironment('RUN_LIVE_SUPABASE_SYNC')
        ? false
        : 'Opt in with --dart-define=RUN_LIVE_SUPABASE_SYNC=true.',
  );
}
