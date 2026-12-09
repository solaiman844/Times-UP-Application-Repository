import 'dart:math';
import '../../shared/models/question.dart';
import 'regrouping_checker.dart';

class QuestionGenerator {
  QuestionGenerator([Random? random]) : random = random ?? Random();
  final Random random;

  Question next({int level = 1, bool? regrouping, int? table}) {
    for (int tries = 0; tries < 5000; tries++) {
      final q = switch (level) {
        2 => Question(
          100 + random.nextInt(9900),
          2 + random.nextInt(8),
          level: 2,
        ),
        3 => Question(
          10 + random.nextInt(90),
          10 + random.nextInt(90),
          level: 3,
        ),
        4 => Question(
          100 + random.nextInt(900),
          10 + random.nextInt(90),
          level: 4,
        ),
        _ => Question(table ?? 1 + random.nextInt(12), 1 + random.nextInt(12)),
      };
      if (regrouping == null || needsRegrouping(q) == regrouping) return q;
    }
    // Bounded generation: known examples keep every set available offline.
    return switch (level) {
      2 => Question(regrouping == true ? 987 : 1111, 2, level: 2),
      3 => Question(
        regrouping == true ? 47 : 11,
        regrouping == true ? 23 : 11,
        level: 3,
      ),
      4 => Question(
        regrouping == true ? 347 : 111,
        regrouping == true ? 23 : 11,
        level: 4,
      ),
      _ => Question(regrouping == true ? 7 : 2, regrouping == true ? 8 : 3),
    };
  }

  List<Question> assessment() => [
    const Question(3, 4),
    const Question(6, 7),
    const Question(8, 9),
    const Question(12, 11),
    const Question(112, 3, level: 2),
    const Question(347, 6, level: 2),
    const Question(2111, 4, level: 2),
    const Question(1234, 7, level: 2),
    const Question(21, 13, level: 3),
    const Question(47, 23, level: 3),
    const Question(112, 12, level: 4),
    const Question(347, 26, level: 4),
  ];
}
