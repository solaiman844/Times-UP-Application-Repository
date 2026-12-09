import 'dart:math';

import 'session_curriculum.dart';

/// Keep instructional examples fixed; draw student tasks from larger banks.
class SessionProblemBank {
  static const size = 30;

  static String identity(SessionItem item) =>
      '${item.prompt.en}|${item.a}|${item.b}|${item.masked}|${item.answer}';

  static List<SessionItem> _expand(
    List<SessionItem> original,
    SessionItem Function(int) generate,
  ) {
    final items = <SessionItem>[];
    final seen = <String>{};
    void add(SessionItem item) {
      if (seen.add(identity(item))) items.add(item);
    }

    original.forEach(add);
    for (var index = 0; items.length < size && index < 1000; index++) {
      add(generate(index));
    }
    if (items.length < size) throw StateError('Not enough distinct problems.');
    return List.unmodifiable(items);
  }

  static List<SessionItem> learn(int session) =>
      _expand([], (index) => SessionCurriculum.learnPractice(session, index));

  /// Thirty resumable questions for each of the three Explore paths.
  static List<SessionItem> explore(int session, int section) => _expand([], (
    index,
  ) {
    if (session == 1) {
      final base = 2 + (index * 5 + index ~/ 11) % 11;
      if (section == 0) {
        final count = 3 + (index * 3 + index ~/ 8) % 8;
        return _conceptWithFactors(
          'Skip count by $base. What is landing $count?',
          'Bumilang nang tig-$base. Ano ang ika-$count na lundag?',
          base * count,
          base,
          count,
          'Add $base for every landing.',
          'Magdagdag ng $base sa bawat lundag.',
        );
      }
      if (section == 1) {
        final rows = 2 + index % 9;
        final columns = 2 + (index * 3 + index ~/ 9) % 9;
        return _conceptWithFactors(
          'Build $rows rows with $columns in each row. How many objects?',
          'Bumuo ng $rows hanay na may tig-$columns. Ilang bagay lahat?',
          rows * columns,
          rows,
          columns,
          'Count $columns once for every row.',
          'Bilangin ang tig-$columns sa bawat hanay.',
        );
      }
      final missing = 2 + index % 4;
      return _conceptWithFactors(
        'Complete the number sequence. What number is missing?',
        'Kumpletuhin ang hanay ng bilang. Anong bilang ang nawawala?',
        base * missing,
        base,
        missing,
        'The sequence increases by $base each time.',
        'Nadadagdagan ng $base ang hanay sa bawat hakbang.',
      );
    }

    final source = SessionCurriculum.learnPractice(
      session,
      index + section * 97,
    );
    final a = source.a;
    final b = source.b;
    if (section == 0 || a == null || b == null) return source;
    if (section == 1) {
      final onesProduct = (a % 10) * (b % 10);
      return _conceptWithFactors(
        'For $a × $b, what is the ones-digit product?',
        'Sa $a × $b, ano ang produkto ng mga digit sa isahan?',
        onesProduct,
        a,
        b,
        'Multiply ${a % 10} by ${b % 10}.',
        'Iparami ang ${a % 10} sa ${b % 10}.',
      );
    }
    return _conceptWithFactors(
      'Complete the product: $a × $b = __',
      'Kumpletuhin ang produkto: $a × $b = __',
      a * b,
      a,
      b,
      'Use the place-value steps, then combine the partial products.',
      'Gamitin ang mga hakbang sa place value at pagsamahin ang bahagyang produkto.',
    );
  });

  static List<SessionItem> carryChallenge() => List.generate(30, (index) {
    final carry = index.isOdd;
    final pair = index ~/ 2;
    final noCarry = [
      for (var factor = 2; factor <= 4; factor++)
        for (var ten = 1; ten <= 9 ~/ factor; ten++)
          for (var one = 0; one <= 9 ~/ factor; one++) (ten * 10 + one, factor),
    ];
    final safe = noCarry[(pair * 7) % noCarry.length];
    final b = carry ? 2 + pair % 3 : safe.$2;
    final tens = 1 + pair ~/ 3;
    final ones = carry ? 6 + pair % 4 : pair % (10 ~/ b);
    final a = tens * 10 + ones;
    // The tens digit can also cause a carry, so keep no-carry factors small.
    final safeA = carry ? a : safe.$1;
    final hint = LessonText(
      'Multiply each digit by $b. A column result of 10 or more needs a carry.',
      'Iparami ang bawat digit sa $b. Kapag 10 o higit ang sagot sa isang hanay, may dala.',
    );
    return SessionItem(
      a: safeA,
      b: b,
      prompt: const LessonText(
        'This multiplication needs carrying. True or false?',
        'Kailangan ng pagdadala. Tama o mali?',
      ),
      answer: carry ? 1 : 0,
      choices: const [1, 0],
      hint: hint,
      explanation: LessonText(
        carry
            ? 'Carry needed: $ones × $b = ${ones * b}, so carry ${(ones * b) ~/ 10} to the tens.'
            : 'No carry: each digit product is below 10. $safeA × $b = ${safeA * b}.',
        carry
            ? 'May dala: $ones × $b = ${ones * b}. Dalhin ang ${(ones * b) ~/ 10} sa sampuan.'
            : 'Walang dala: mas mababa sa 10 ang bawat produkto. $safeA × $b = ${safeA * b}.',
      ),
    );
  });

  static List<SessionItem> play(int session) =>
      _expand(SessionCurriculum.play(session), (index) {
        if (session == 1) {
          return SessionItem.product(
            2 + index % 11,
            2 + (index * 3 + index ~/ 11) % 11,
          );
        }
        if (session == 6) {
          final a = 124 + index * 173 % 9000;
          final b = 12 + index * 7 % 78;
          if (index % 3 == 0) return SessionItem.product(a, b);
          final digits = '$a';
          final place = 1 + index % (digits.length - 1);
          return SessionItem.product(
            a,
            b,
            masked: digits.replaceRange(place, place + 1, '_'),
            digit: int.parse(digits[place]),
          );
        }
        if (session >= 7) return _groupProblem('hard', index);
        return SessionCurriculum.learnPractice(session, index);
      });

  static SessionItem _groupProblem(String level, int index) => switch (level) {
    'easy' => SessionItem.product(12 + index * 7 % 38, 12 + index * 3 % 18),
    'average' => SessionItem.product(
      52 + index * 41 % 398,
      12 + index * 3 % 27,
    ),
    _ => SessionItem.product(111 + index * 71 % 789, 12 + index * 7 % 78),
  };

  static List<SessionItem> group(String level) => _expand(
    SessionCurriculum.group(level),
    (index) => _groupProblem(level, index),
  );

  static List<SessionItem> diagnostic(int session) =>
      _expand(SessionCurriculum.diagnostic(session), (index) {
        final a = 2 + index % 11;
        final b = 2 + (index * 3 + index ~/ 11) % 11;
        if (session == 1) return SessionItem.product(a, b);
        final digit = 1 + index % 9;
        final ones = (index * 3 + 2) % 10;
        final number = digit * 10 + ones;
        switch (index % 5) {
          case 0:
            return SessionItem.product(a, b);
          case 1:
            final place = session >= 5 ? 100 : 10;
            final value = digit * place + ones;
            return _concept(
              'What is the value of $digit in $value?',
              'Ano ang halaga ng $digit sa $value?',
              digit * place,
              'Multiply the digit by its place value: $digit × $place.',
              'Iparami ang digit sa halaga ng puwesto: $digit × $place.',
            );
          case 2:
            final carry = 1 + index ~/ 5 % 8;
            return _concept(
              '$a × $b + $carry = ?',
              '$a × $b + $carry = ?',
              a * b + carry,
              'Multiply first, then add $carry.',
              'Iparami muna, saka idagdag ang $carry.',
            );
          case 3:
            return _concept(
              'How many tens are in $number?',
              'Ilang sampuan mayroon sa $number?',
              digit,
              '$number is $digit tens and $ones ones.',
              'Ang $number ay $digit na sampuan at $ones na isahan.',
            );
          default:
            if (session < 6) {
              return _concept(
                '${a + 5} + $b = ?',
                '${a + 5} + $b = ?',
                a + 5 + b,
                'Make a ten, then add the remaining ones.',
                'Bumuo ng sampuan, saka idagdag ang natitirang isahan.',
              );
            }
            final first = 21 + index * 7 % 79;
            final second = 12 + index * 3 % 77;
            return _concept(
              'First partial product of $first × $second?',
              'Unang bahagyang produkto ng $first × $second?',
              first * (second % 10),
              'Multiply $first by the ones digit ${second % 10}.',
              'Iparami ang $first sa digit na ${second % 10} sa isahan.',
            );
        }
      });

  static SessionItem _concept(
    String en,
    String fil,
    int answer,
    String hintEn,
    String hintFil,
  ) => SessionItem(
    prompt: LessonText(en, fil),
    answer: answer,
    hint: LessonText(hintEn, hintFil),
    explanation: LessonText(hintEn, hintFil),
  );

  static SessionItem _conceptWithFactors(
    String en,
    String fil,
    int answer,
    int a,
    int b,
    String hintEn,
    String hintFil,
  ) => SessionItem(
    prompt: LessonText(en, fil),
    answer: answer,
    a: a,
    b: b,
    hint: LessonText(hintEn, hintFil),
    explanation: LessonText(hintEn, hintFil),
  );

  static int roundLength(int session, {bool diagnostic = false}) =>
      diagnostic || session == 4
      ? 5
      : session >= 7
      ? 20
      : 10;

  static List<SessionItem> draw(
    int session, {
    bool diagnostic = false,
    String groupLevel = 'hard',
    Random? random,
  }) {
    final bank = diagnostic
        ? SessionProblemBank.diagnostic(session)
        : session == 2
        ? carryChallenge()
        : session >= 7
        ? group(groupLevel)
        : play(session);
    final rng = random ?? Random.secure();
    List<SessionItem> pick(Iterable<SessionItem> pool, int count) =>
        (pool.toList()..shuffle(rng)).take(count).toList();
    final List<SessionItem> selected;
    if (diagnostic && session > 1) {
      selected = [
        ...pick(bank.where((item) => item.a != null), 2),
        ...pick(bank.where((item) => item.a == null), 3),
      ];
    } else if (!diagnostic && session == 2) {
      selected = [
        ...pick(bank.where((item) => item.answer == 1), 5),
        ...pick(bank.where((item) => item.answer == 0), 5),
      ];
    } else if (!diagnostic && session == 6) {
      selected = [
        ...pick(bank.where((item) => item.masked != null), 6),
        ...pick(bank.where((item) => item.masked == null), 4),
      ];
    } else {
      selected = pick(bank, roundLength(session, diagnostic: diagnostic));
    }
    return selected..shuffle(rng);
  }

  static List<SessionItem> restore(List<dynamic> data) => [
    for (final item in data)
      SessionItem.fromJson(Map<String, dynamic>.from(item as Map)),
  ];
}
