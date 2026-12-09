import 'package:supabase_flutter/supabase_flutter.dart';
import 'teacher_snapshot.dart';

class TeacherAccessDenied implements Exception {
  const TeacherAccessDenied();
  @override
  String toString() =>
      'Your teacher account needs school administrator approval before downloading student data.';
}

class TeacherCloud {
  TeacherCloud(this.client, this.project);
  final SupabaseClient client;
  final String project;
  static const timeout = Duration(seconds: 30);
  Future<TeacherSnapshot> download(String teacherId) async {
    if (client.auth.currentUser?.id != teacherId) {
      throw StateError('Sign in with your teacher account first.');
    }
    final profile = await client
        .from('teacher_profiles')
        .select('is_approved')
        .eq('user_id', teacherId)
        .maybeSingle()
        .timeout(timeout);
    if (profile?['is_approved'] != true) throw const TeacherAccessDenied();
    final roster = <Map<String, dynamic>>[];
    for (var offset = 0; ; offset += 200) {
      final page = await client
          .from('teacher_dashboard_students')
          .select()
          .eq('teacher_user_id', teacherId)
          .order('student_user_id')
          .order('learner_id')
          .range(offset, offset + 199)
          .timeout(timeout);
      roster.addAll(page);
      if (page.length < 200) break;
    }
    final allowed = {
      for (final student in roster)
        teacherLearnerKey(
          '${student['student_user_id']}',
          '${student['learner_id']}',
        ),
    };
    final backups = <String, Map<String, dynamic>>{};
    // RLS limits this query to the approved teacher's roster, even on laptops
    // that have never seen a particular learner before.
    for (var offset = 0; allowed.isNotEmpty; offset += 200) {
      final page = await client
          .from('student_sessions')
          .select('user_id,learner_id,record')
          .eq('session_key', 'learner-backup:v1')
          .order('user_id')
          .order('learner_id')
          .range(offset, offset + 199)
          .timeout(timeout);
      for (final row in page) {
        final key = teacherLearnerKey(
          '${row['user_id']}',
          '${row['learner_id']}',
        );
        if (allowed.contains(key)) {
          backups[key] = Map<String, dynamic>.from(row['record'] as Map);
        }
      }
      if (page.length < 200) break;
    }
    return TeacherSnapshot(
      teacherId: teacherId,
      project: project,
      syncedAt: DateTime.now().toUtc(),
      students: roster,
      backups: backups,
    );
  }
}
