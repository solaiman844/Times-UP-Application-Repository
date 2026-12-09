import '../../shared/models/student_progress.dart';

/// A reportable answer; curriculum answers may ask for a digit or a partial
/// product, so their expected answer must never be replaced with a * b.
class LearningResponse {
  const LearningResponse({
    required this.key,
    required this.session,
    required this.mode,
    required this.prompt,
    required this.given,
    required this.expected,
    required this.correct,
    required this.hinted,
    required this.date,
    this.attempt,
    this.record,
    this.detail,
  });
  final String key, session, mode, prompt;
  final Object? given;
  final int expected;
  final bool correct, hinted;
  final DateTime date;
  final Attempt? attempt;
  final Map<String, dynamic>? record;
  final Map<String, dynamic>? detail;

  static List<LearningResponse> collect(
    List<Attempt> attempts,
    List<Map<String, dynamic>> records,
  ) {
    final result = <LearningResponse>[
      for (final entry in attempts.indexed)
        LearningResponse(
          key: 'attempt:${entry.$1}',
          session: entry.$2.session,
          mode: entry.$2.mode,
          prompt: entry.$2.question.label,
          given: entry.$2.given,
          expected: entry.$2.question.answer,
          correct: entry.$2.correct,
          hinted: entry.$2.hinted,
          date: entry.$2.date,
          attempt: entry.$2,
        ),
    ];
    for (final record in records) {
      if (record['scope'] == 'group-member') {
        continue; // Same group answers, not extra attempts.
      }
      final answers =
          record['answers'] as List? ??
          (record['sector'] == 'individual-exit'
              ? [
                  {...record, 'expected': 288},
                ]
              : []);
      for (final entry in answers.indexed) {
        final answer = entry.$2 as Map;
        if (answer['expected'] is! int || answer['correct'] is! bool) continue;
        final factors = answer['a'] != null && answer['b'] != null
            ? '${answer['a']} × ${answer['b']}'
            : null;
        result.add(
          LearningResponse(
            key: 'record:${record['id']}:${entry.$1}',
            session: 'record:${record['id']}',
            mode: '${record['sector'] ?? 'session'}',
            prompt:
                '${answer['prompt'] ?? factors ?? 'Question ${(answer['item'] as int? ?? answer['page'] as int? ?? entry.$1) + 1}'}',
            given: answer['answer'],
            expected: answer['expected'] as int,
            correct: answer['correct'] as bool,
            hinted: answer['hinted'] == true,
            date:
                DateTime.tryParse('${record['date']}') ??
                DateTime.fromMillisecondsSinceEpoch(0),
            record: record,
            detail: Map<String, dynamic>.from(answer),
          ),
        );
      }
    }
    return result;
  }
}
