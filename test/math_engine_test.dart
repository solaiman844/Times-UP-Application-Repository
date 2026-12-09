import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:math_world/src/core/math_engine/question_generator.dart';
import 'package:math_world/src/core/math_engine/regrouping_checker.dart';
import 'package:math_world/src/core/math_engine/step_solver.dart';
import 'package:math_world/src/shared/models/question.dart';

void main() {
  test('All levels generate correct ranges and requested regrouping', () {
    final generator = QuestionGenerator(Random(42));
    for (int level = 1; level <= 4; level++) {
      for (final regroup in [false, true]) {
        for (int i = 0; i < 100; i++) {
          final q = generator.next(level: level, regrouping: regroup);
          expect(q.level, level);
          expect(needsRegrouping(q), regroup, reason: q.fact);
          expect(q.answer, lessThanOrEqualTo(1000000));
          switch (level) {
            case 1:
              expect(q.a, inInclusiveRange(1, 12));
              expect(q.b, inInclusiveRange(1, 12));
            case 2:
              expect(q.a, inInclusiveRange(100, 9999));
              expect(q.b, inInclusiveRange(1, 9));
            case 3:
              expect(q.a, inInclusiveRange(10, 99));
              expect(q.b, inInclusiveRange(10, 99));
            case 4:
              expect(q.a, inInclusiveRange(100, 999));
              expect(q.b, inInclusiveRange(10, 99));
          }
        }
      }
    }
  });
  test('Regrouping includes carry when adding partial products', () {
    expect(needsRegrouping(const Question(33, 22)), isTrue);
    expect(needsRegrouping(const Question(11, 11)), isFalse);
    expect(needsRegrouping(const Question(47, 23)), isTrue);
  });
  test('47 × 23 steps show carries, zero and correct partial sum', () {
    final steps = solveSteps(const Question(47, 23));
    expect(steps.join(' '), contains('carry 2 to tens'));
    expect(steps.join(' '), contains('placeholder zero: 94 × 10 = 940'));
    expect(steps.last, '141 + 940 = 1081');
    expect(placeParts(3047), [3000, 40, 7]);
    expect(
      solveSteps(const Question(9999, 99)).last,
      '89991 + 899910 = 989901',
    );
  });
  test('Assessment has 12 questions spanning all four levels', () {
    final questions = QuestionGenerator().assessment();
    expect(questions.length, 12);
    expect(questions.map((q) => q.level).toSet(), {1, 2, 3, 4});
  });
}
