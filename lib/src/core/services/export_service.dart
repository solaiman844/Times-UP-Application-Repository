import 'package:flutter/services.dart';
import 'storage_service.dart';

class ExportService {
  static String cell(Object? value) {
    var text = value?.toString() ?? '';
    if (RegExp(r'^[=+@\-\t\r]').hasMatch(text)) text = "'$text";
    return '"${text.replaceAll('"', '""')}"';
  }

  static String csv(LearningStore store) => [
    [
      'learner_id',
      'session',
      'mode',
      'completed',
      'date',
      'level',
      'a',
      'b',
      'answer',
      'given',
      'correct',
      'hinted',
      'seconds',
    ].map(cell).join(','),
    for (final a in store.attempts)
      [
        store.learner,
        a.session,
        a.mode,
        store.completedSessions.contains(a.session),
        a.date.toIso8601String(),
        a.question.level,
        a.question.a,
        a.question.b,
        a.question.answer,
        a.given,
        a.correct,
        a.hinted,
        a.seconds.toStringAsFixed(2),
      ].map(cell).join(','),
  ].join('\r\n');
  static Future<bool> save(LearningStore store) async =>
      await const MethodChannel('mathlab/device').invokeMethod<bool>(
        'exportCsv',
        {'filename': 'mathlab-${store.learner}.csv', 'content': csv(store)},
      ) ??
      false;
}
