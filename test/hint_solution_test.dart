import 'package:flutter_test/flutter_test.dart';
import 'package:math_world/src/features/game_selection/models/hint_solution.dart';
import 'package:math_world/src/features/game_selection/models/session_curriculum.dart';
import 'package:math_world/src/features/game_selection/models/session_problem_bank.dart';

void main() {
  num evaluate(String expression) {
    final sum = expression.split(' + ');
    if (sum.length > 1) return sum.map(evaluate).reduce((a, b) => a + b);
    for (final op in [' × ', ' − ', ' ÷ ']) {
      final parts = expression.split(op);
      if (parts.length == 2) {
        final a = evaluate(parts[0]);
        final b = evaluate(parts[1]);
        return switch (op) {
          ' × ' => a * b,
          ' − ' => a - b,
          _ => a / b,
        };
      }
    }
    return int.parse(expression);
  }

  test(
    'every saved curriculum bank has bilingual steps with accurate equations',
    () {
      for (var session = 1; session <= 8; session++) {
        for (final item in [
          ...SessionProblemBank.play(session),
          ...SessionProblemBank.learn(session),
          ...SessionProblemBank.diagnostic(session),
        ]) {
          final solution = HintSolution.fromItem(item, lattice: session == 4);
          expect(solution.steps, isNotEmpty);
          for (final step in solution.steps) {
            expect(step.description.en, isNotEmpty);
            expect(step.description.fil, isNotEmpty);
            final sides = step.equation.split(' = ');
            if (sides.length == 2) {
              expect(
                evaluate(sides[0]),
                evaluate(sides[1]),
                reason: '${item.prompt.en}: ${step.equation}',
              );
            }
          }
        }
      }
    },
  );

  test('carrying builds the answer from right to left', () {
    final steps = HintSolution.fromItem(SessionItem.product(26, 3)).steps;
    expect(steps[0].equation, '6 × 3 = 18');
    expect(steps[0].working, '?8');
    expect(steps[0].description.en, contains('Carry 1'));
    expect(steps[1].equation, '2 × 3 + 1 = 7');
    expect(steps[1].working, '78');
    expect(steps.last.equation, '26 × 3 = 78');
  });

  test('partial products and missing digits solve the requested quantity', () {
    final first = SessionCurriculum.learnPractice(6, 1);
    final second = SessionCurriculum.learnPractice(6, 2);
    for (final item in [first, second]) {
      final finalEquation = HintSolution.fromItem(item).steps.last.equation;
      expect(finalEquation.endsWith('= ${item.answer}'), true);
      expect(item.answer, isNot(item.a! * item.b!));
    }
    final masked = SessionItem.product(114, 12, masked: '11_', digit: 4);
    final steps = HintSolution.fromItem(masked).steps;
    expect(steps.map((step) => step.equation), contains('48 ÷ 12 = 4'));
    expect(steps.last.equation, '114 × 12 = 1368');
  });

  test('square method demonstrates boxes and diagonals including carries', () {
    final steps = HintSolution.fromItem(
      SessionItem.product(36, 16),
      lattice: true,
    ).steps;
    expect(
      steps.where((step) => step.description.en.startsWith('Box')),
      hasLength(4),
    );
    expect(
      steps.where((step) => step.description.en.startsWith('Diagonal')),
      hasLength(4),
    );
    expect(steps.any((step) => step.description.en.contains('carry 1')), true);
    expect(steps.last.equation, '36 × 16 = 576');
  });

  test('simulation steps match rows, equal groups and jump size', () {
    final array = HintSolution.simulation(2, 3, 'array');
    final line = HintSolution.simulation(2, 3, 'line');
    final grouping = HintSolution.simulation(2, 3, 'grouping');
    expect(array.steps.first.equation, '0 + 3 = 3');
    expect(array.steps.last.equation, '2 × 3 = 6');
    for (final solution in [line, grouping]) {
      expect(solution.steps.first.equation, '0 + 2 = 2');
      expect(solution.steps.last.equation, '3 × 2 = 6');
    }
  });

  test('Learn hints follow the method taught in each session', () {
    final table = HintSolution.fromItem(SessionItem.product(3, 4), session: 1);
    expect(table.steps.first.equation, '3 × 1 = 3');
    expect(table.steps.last.equation, '3 × 4 = 12');
    final missing = SessionCurriculum.learnPractice(1, 1);
    final factor = HintSolution.fromItem(missing, session: 1);
    expect(factor.steps.last.description.en, contains('missing factor'));

    final noCarry = HintSolution.fromItem(
      SessionItem.product(12, 2),
      session: 2,
    );
    expect(noCarry.steps.first.equation, '2 × 2 = 4');
    expect(noCarry.steps.first.description.en, contains('no carry'));
    final carrying = HintSolution.fromItem(
      SessionItem.product(14, 5),
      session: 3,
    );
    expect(carrying.steps.first.description.en, contains('Carry 2'));
    expect(carrying.steps[1].equation, '1 × 5 + 2 = 7');

    final square = HintSolution.fromItem(
      SessionItem.product(23, 12),
      session: 4,
    );
    expect(square.representation, 'lattice');
    expect(square.steps.first.revealedBoxes, 1);
    expect(square.steps.any((step) => step.diagonal == 0), isTrue);
    final large = HintSolution.fromItem(
      SessionItem.product(675, 9),
      session: 5,
    );
    expect(large.steps.first.equation, '5 × 9 = 45');
    expect(large.steps.last.equation, '675 × 9 = 6075');
    for (final session in [6, 7, 8]) {
      final partials = HintSolution.fromItem(
        SessionItem.product(675, 19),
        session: session,
      );
      expect(partials.steps[0].equation, '675 × 9 = 6075');
      expect(partials.steps[1].equation, '675 × 10 = 6750');
      expect(partials.steps.last.equation, '675 × 19 = 12825');
    }
  });

  test('every Learn hint uses accurate equations for its session', () {
    for (var session = 1; session <= 8; session++) {
      for (final item in SessionProblemBank.learn(session)) {
        final solution = HintSolution.fromItem(item, session: session);
        expect(solution.steps, isNotEmpty);
        for (final step in solution.steps) {
          final sides = step.equation.split(' = ');
          if (sides.length == 2) {
            expect(
              evaluate(sides[0]),
              evaluate(sides[1]),
              reason: 'Session $session: ${step.equation}',
            );
          }
        }
      }
    }
  });
}
