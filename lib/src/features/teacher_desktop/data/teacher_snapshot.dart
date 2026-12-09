import '../../../core/services/learning_responses.dart';
import '../../../shared/models/student_progress.dart';

String teacherLearnerKey(String user, String learner) => '$user/$learner';

class TeacherSnapshot {
  TeacherSnapshot({
    required this.teacherId,
    required this.project,
    required this.syncedAt,
    required this.students,
    required this.backups,
  });
  final String teacherId, project;
  final DateTime syncedAt;
  final List<Map<String, dynamic>> students;
  final Map<String, Map<String, dynamic>> backups;

  Map<String, dynamic> toJson() => {
    'version': 1,
    'teacherId': teacherId,
    'project': project,
    'syncedAt': syncedAt.toUtc().toIso8601String(),
    'students': students,
    'backups': backups,
  };

  factory TeacherSnapshot.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1) {
      throw const FormatException('Unsupported cache version.');
    }
    return TeacherSnapshot(
      teacherId: json['teacherId'] as String,
      project: json['project'] as String,
      syncedAt: DateTime.parse(json['syncedAt'] as String),
      students: (json['students'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList(),
      backups: (json['backups'] as Map).map(
        (key, value) =>
            MapEntry('$key', Map<String, dynamic>.from(value as Map)),
      ),
    );
  }

  late final List<TeacherLearnerReport> reports = [
    for (final row in students)
      TeacherLearnerReport(
        row,
        backups[teacherLearnerKey(
          '${row['student_user_id']}',
          '${row['learner_id']}',
        )],
      ),
  ];
}

class TeacherLearnerReport {
  TeacherLearnerReport(this.summary, this.backup) {
    try {
      if (backup?['format'] != 'mathlab-backup' ||
          backup?['version'] != 1 ||
          backup?['learner'] != summary['learner_id']) {
        return;
      }
      final data = Map<String, dynamic>.from(backup!['data'] as Map);
      final attempts = (data['attempts'] as List)
          .map((e) => Attempt.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      records = (data['sessionRecords'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      responses = LearningResponse.collect(attempts, records);
      progress = Map<String, dynamic>.from(data['sessionProgress'] as Map);
      hasDetails = true;
    } catch (_) {
      hasDetails = false;
      records = [];
      responses = [];
      progress = {};
    }
  }
  final Map<String, dynamic> summary;
  final Map<String, dynamic>? backup;
  bool hasDetails = false;
  List<Map<String, dynamic>> records = [];
  List<LearningResponse> responses = [];
  Map<String, dynamic> progress = {};
  String get name => '${summary['display_name'] ?? summary['learner_id']}';
  String get learner => '${summary['learner_id']}';
  String get userId => '${summary['student_user_id']}';
  int get total => hasDetails
      ? responses.length
      : (summary['total_attempts'] as num? ?? 0).toInt();
  int get correct => hasDetails
      ? responses.where((r) => r.correct).length
      : (summary['correct_answers'] as num? ?? 0).toInt();
  double get accuracy => total == 0 ? 0 : correct / total;
  int get completedActivities => progress.values.fold<int>(
    0,
    (sum, value) => sum + (value as num).toInt().clamp(0, 5),
  );
  DateTime? get studentUpdatedAt =>
      DateTime.tryParse('${summary['device_updated_at']}');

  SessionLearningStats sessionStats(int session) {
    final answers = responses
        .where((response) => response.record?['session'] == session)
        .toList();
    return SessionLearningStats(
      session: session,
      completed: (progress['$session'] as num? ?? 0).toInt().clamp(0, 5),
      answers: answers.length,
      correct: answers.where((answer) => answer.correct).length,
      hints: answers.where((answer) => answer.hinted).length,
    );
  }

  LevelLearningStats levelStats(int level) {
    final answers = responses
        .where((response) => response.attempt?.question.level == level)
        .toList();
    return LevelLearningStats(
      level: level,
      answers: answers.length,
      correct: answers.where((answer) => answer.correct).length,
      hints: answers.where((answer) => answer.hinted).length,
    );
  }

  int get hintsUsed => responses.where((answer) => answer.hinted).length;
  int get mistakes => total - correct;

  DateTime? get lastLearningAt {
    final dates = responses
        .map((response) => response.date)
        .where((date) => date.millisecondsSinceEpoch > 0)
        .toList();
    if (studentUpdatedAt case final updated?) dates.add(updated);
    if (dates.isEmpty) return null;
    dates.sort();
    return dates.last;
  }
}

class SessionLearningStats {
  const SessionLearningStats({
    required this.session,
    required this.completed,
    required this.answers,
    required this.correct,
    required this.hints,
  });

  final int session, completed, answers, correct, hints;
  double? get accuracy => answers == 0 ? null : correct / answers;
}

class LevelLearningStats {
  const LevelLearningStats({
    required this.level,
    required this.answers,
    required this.correct,
    required this.hints,
  });

  final int level, answers, correct, hints;
  double? get accuracy => answers == 0 ? null : correct / answers;
}
