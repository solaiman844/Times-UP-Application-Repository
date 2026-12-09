import 'package:supabase_flutter/supabase_flutter.dart';

import 'teacher_snapshot.dart';

class TeacherRosterService {
  const TeacherRosterService(this.client, this.teacherId);

  final SupabaseClient client;
  final String teacherId;

  Future<void> remove(TeacherLearnerReport report) async {
    if (client.auth.currentUser?.id != teacherId) {
      throw StateError('Sign in with the active teacher account first.');
    }
    await client
        .rpc(
          'remove_student_from_teacher_roster',
          params: {
            'p_student_user_id': report.userId,
            'p_learner_id': report.learner,
          },
        )
        .timeout(const Duration(seconds: 30));
  }
}
