import 'dart:convert';
import 'dart:io';

import '../../../core/services/learner_backup.dart';
import 'teacher_snapshot.dart';

class TeacherStudentExport {
  const TeacherStudentExport._();

  static Future<File> save(
    TeacherLearnerReport report,
    Directory accountDirectory,
  ) async {
    final backup = report.backup;
    if (!report.hasDetails || backup == null) {
      throw const FormatException(
        'This student must sync full learning data before it can be exported.',
      );
    }
    final content = const JsonEncoder.withIndent('  ').convert(backup);
    final parsed = LearnerBackup.parse(content);
    if (parsed.learner != report.learner) {
      throw const FormatException(
        'The student backup identity does not match.',
      );
    }
    final safeLearner = report.learner.replaceAll(
      RegExp(r'[^a-zA-Z0-9_-]'),
      '_',
    );
    final directory = Directory('${accountDirectory.path}/exports/students');
    await directory.create(recursive: true);
    final stamp = DateTime.now().toUtc().toIso8601String().replaceAll(':', '-');
    final file = File('${directory.path}/TimesUP-$safeLearner-$stamp.json');
    await file.writeAsString(content, flush: true);
    return file;
  }
}
