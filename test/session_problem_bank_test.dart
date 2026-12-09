import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:math_world/src/core/math_engine/regrouping_checker.dart';
import 'package:math_world/src/shared/models/question.dart';
import 'package:math_world/src/features/game_selection/models/session_problem_bank.dart';

void main() {
  test(
    'all eight sessions have 30 distinct Diagnostic, Play and Learn problems',
    () {
      for (var session = 1; session <= 8; session++) {
        for (final bank in [
          SessionProblemBank.diagnostic(session),
          SessionProblemBank.play(session),
          SessionProblemBank.learn(session),
        ]) {
          expect(bank, hasLength(30), reason: 'Session $session');
          expect(bank.map(SessionProblemBank.identity).toSet(), hasLength(30));
          for (final item in bank) {
            expect(item.answer, inInclusiveRange(0, 1000000));
            expect(item.prompt.en, isNotEmpty);
            expect(item.prompt.fil, isNotEmpty);
            expect(item.hint.en, isNotEmpty);
            if (item.choices != null) {
              expect(item.choices, contains(item.answer));
            }
          }
        }
      }
      for (final level in ['easy', 'average', 'hard']) {
        final bank = SessionProblemBank.group(level);
        expect(bank, hasLength(30));
        expect(bank.map(SessionProblemBank.identity).toSet(), hasLength(30));
      }
    },
  );

  test(
    'generated products, missing digits and regrouping match the session topic',
    () {
      for (var session = 1; session <= 8; session++) {
        for (final item in SessionProblemBank.play(session)) {
          if (item.masked != null) {
            expect(
              item.masked!.replaceFirst('_', '${item.answer}'),
              '${item.a}',
            );
          } else {
            expect(item.answer, item.a! * item.b!);
          }
          if (session == 2) {
            expect(needsRegrouping(Question(item.a!, item.b!)), false);
          }
          if (session == 3) {
            expect(needsRegrouping(Question(item.a!, item.b!)), true);
          }
          if (session == 5) {
            expect(item.a, inInclusiveRange(100, 9999));
            expect(item.b, inInclusiveRange(1, 9));
          }
        }
      }
    },
  );

  test(
    'rounds sample without repetition and keep the gameplay counts and skill mix',
    () {
      for (var session = 1; session <= 8; session++) {
        for (final diagnostic in [false, true]) {
          final round = SessionProblemBank.draw(
            session,
            diagnostic: diagnostic,
            random: Random(20 + session),
          );
          expect(
            round,
            hasLength(
              diagnostic || session == 4
                  ? 5
                  : session >= 7
                  ? 20
                  : 10,
            ),
          );
          expect(
            round.map(SessionProblemBank.identity).toSet(),
            hasLength(round.length),
          );
          if (diagnostic && session > 1) {
            expect(round.where((item) => item.a == null), hasLength(3));
          }
          if (!diagnostic && session == 6) {
            expect(round.where((item) => item.masked != null), hasLength(6));
          }
        }
      }
    },
  );

  test('separate random seeds change the selection and question order', () {
    for (var session = 1; session <= 8; session++) {
      final first = SessionProblemBank.draw(
        session,
        random: Random(1),
      ).map(SessionProblemBank.identity).toList();
      final repeat = SessionProblemBank.draw(
        session,
        random: Random(1),
      ).map(SessionProblemBank.identity).toList();
      final other = SessionProblemBank.draw(
        session,
        random: Random(2),
      ).map(SessionProblemBank.identity).toList();
      expect(repeat, first);
      expect(other, isNot(first));
    }
  });

  test(
    'saved question snapshots restore factors, choices, languages and answer order',
    () {
      for (var session = 1; session <= 8; session++) {
        for (final bank in [
          SessionProblemBank.diagnostic(session),
          SessionProblemBank.play(session),
        ]) {
          final encoded = jsonEncode(
            bank.map((item) => item.toJson()).toList(),
          );
          final restored = SessionProblemBank.restore(
            jsonDecode(encoded) as List,
          );
          expect(
            jsonEncode(restored.map((item) => item.toJson()).toList()),
            encoded,
          );
        }
      }
    },
  );
}
