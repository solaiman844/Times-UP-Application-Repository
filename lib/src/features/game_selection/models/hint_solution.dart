import 'dart:math' as math;

import 'session_curriculum.dart';

class HintStep {
  const HintStep(
    this.equation,
    this.description, {
    this.working,
    this.groups,
    this.groupSize,
    this.totalGroups,
    this.latticeA,
    this.latticeB,
    this.revealedBoxes,
    this.diagonal,
    this.arrayRows,
    this.arrayColumns,
    this.arrayPlace,
  });
  final String equation;
  final LessonText description;
  final String? working;
  final int? groups, groupSize, totalGroups;
  final int? latticeA, latticeB, revealedBoxes, diagonal;
  final int? arrayRows, arrayColumns, arrayPlace;
}

/// Build the demonstration from the actual saved question, not a sample task.
class HintSolution {
  const HintSolution(this.steps, {this.representation = 'grouping'});
  final List<HintStep> steps;
  final String representation;

  static HintStep _step(
    String equation,
    String en,
    String fil, {
    String? working,
  }) => HintStep(equation, LessonText(en, fil), working: working);

  static HintStep _answer(SessionItem item) => _step(
    '${item.answer}',
    'The answer to this question is ${item.answer}.',
    'Ang sagot sa tanong na ito ay ${item.answer}.',
  );

  factory HintSolution.simulation(int first, int second, String model) =>
      HintSolution(
        _groups(
          model == 'array' ? first : second,
          model == 'array' ? second : first,
        ),
        representation: model,
      );

  factory HintSolution.fromItem(
    SessionItem item, {
    bool lattice = false,
    int? session,
  }) {
    final a = item.a;
    final b = item.b;
    if (session == 1 && a == null) {
      final match = RegExp(
        r'(\d+)\s*×\s*\?\s*=\s*(\d+)',
      ).firstMatch(item.prompt.en);
      if (match != null) {
        return HintSolution(
          _table(int.parse(match[1]!), item.answer, missingFactor: true),
          representation: 'line',
        );
      }
    }
    if (a != null && b != null) {
      if (item.masked != null) return HintSolution(_missingDigit(item));
      if (item.answer != a * b) {
        final multiplier = item.prompt.en.contains('second')
            ? b ~/ 10 * 10
            : b % 10;
        if (a * multiplier == item.answer) {
          return HintSolution([
            _step(
              '$b = ${b ~/ 10 * 10} + ${b % 10}',
              'Separate the tens and ones. Use only the part requested.',
              'Paghiwalayin ang sampuan at isahan. Gamitin ang bahaging hinihingi.',
            ),
            ..._product(a, multiplier, forceColumns: session != null),
          ]);
        }
      } else {
        if (session == 1) {
          return HintSolution(_table(a, b), representation: 'line');
        }
        if (session == 2) {
          return HintSolution(_placeValueArrays(a, b), representation: 'array');
        }
        if (lattice || session == 4) {
          return HintSolution(_lattice(a, b), representation: 'lattice');
        }
        return HintSolution(
          _product(
            a,
            b,
            forceColumns: session == 2 || session == 3 || session == 5,
          ),
        );
      }
    }
    return HintSolution(_concept(item));
  }

  static List<HintStep> _placeValueArrays(int a, int b) {
    final columnSteps = _product(a, b, forceColumns: true);
    final digits = '$a'.split('').reversed.map(int.parse).toList();
    var place = 1;
    final result = <HintStep>[];
    for (var index = 0; index < digits.length; index++) {
      final digit = digits[index];
      final step = columnSteps[index];
      final label = place == 1
          ? 'ones'
          : place == 10
          ? 'tens'
          : 'hundreds';
      final labelFil = place == 1
          ? 'isahan'
          : place == 10
          ? 'sampuan'
          : 'sandaan';
      result.add(
        HintStep(
          step.equation,
          LessonText(
            '$b rows of $digit $label make ${digit * b} $label. ${step.description.en}',
            '$b hanay ng $digit na $labelFil ay ${digit * b} na $labelFil. ${step.description.fil}',
          ),
          working: step.working,
          arrayRows: b,
          arrayColumns: digit,
          arrayPlace: place,
        ),
      );
      place *= 10;
    }
    result.addAll(columnSteps.skip(digits.length));
    return result;
  }

  static List<HintStep> _table(
    int base,
    int count, {
    bool missingFactor = false,
  }) => [
    for (var index = 1; index <= count; index++)
      HintStep(
        '$base × $index = ${base * index}',
        LessonText(
          'In the $base times table, count $index groups of $base.',
          'Sa talahanayan ng $base, bilangin ang $index na pangkat na tig-$base.',
        ),
        groups: index,
        groupSize: base,
        totalGroups: count,
      ),
    if (missingFactor)
      _step(
        '$base × $count = ${base * count}',
        'The product is ${base * count} at row $count, so the missing factor is $count.',
        'Nasa hanay $count ang produktong ${base * count}, kaya $count ang nawawalang factor.',
      ),
  ];

  static List<HintStep> _groups(int count, int size) => [
    for (var group = 1; group <= count; group++)
      HintStep(
        '${(group - 1) * size} + $size = ${group * size}',
        LessonText(
          'Group $group of $count: add $size more. The running total is ${group * size}.',
          'Pangkat $group sa $count: magdagdag ng $size. Ang kabuuan ay ${group * size}.',
        ),
        groups: group,
        groupSize: size,
        totalGroups: count,
      ),
    _step(
      '$count × $size = ${count * size}',
      'All $count groups together make ${count * size}.',
      'Ang lahat ng $count na pangkat ay may kabuuang ${count * size}.',
    ),
  ];

  static List<HintStep> _product(int a, int b, {bool forceColumns = false}) {
    if (!forceColumns && a <= 12 && b <= 12 && a > 0 && b > 0) {
      return _groups(a, b);
    }
    if (b >= 10) {
      final steps = <HintStep>[];
      final partials = <int>[];
      var place = 1;
      for (final digit in '$b'.split('').reversed.map(int.parse)) {
        final value = digit * place;
        partials.add(a * value);
        steps.add(
          _step(
            '$a × $value = ${a * value}',
            place == 1
                ? 'Multiply by $digit ones to get the first partial product.'
                : 'The digit $digit represents $value. Multiply by $value; keep the place-value zero${place > 10 ? 's' : ''}.',
            place == 1
                ? 'Iparami sa $digit na isahan para sa unang bahagyang produkto.'
                : 'Ang digit na $digit ay kumakatawan sa $value. Iparami sa $value at panatilihin ang sero sa tamang puwesto.',
          ),
        );
        place *= 10;
      }
      steps.add(
        _step(
          '${partials.join(' + ')} = ${a * b}',
          'Align the partial products by place value, then add them.',
          'Ihanay ang mga bahagyang produkto ayon sa puwesto, saka idagdag.',
        ),
      );
      steps.add(
        _step(
          '$a × $b = ${a * b}',
          'This is the whole product.',
          'Ito ang kabuuang produkto.',
        ),
      );
      return steps;
    }
    final steps = <HintStep>[];
    var carry = 0;
    var suffix = '';
    var column = 0;
    for (final digit in '$a'.split('').reversed.map(int.parse)) {
      final incoming = carry;
      final value = digit * b + incoming;
      carry = value ~/ 10;
      suffix = '${value % 10}$suffix';
      final placesEn = [
        'ones',
        'tens',
        'hundreds',
        'thousands',
        'ten-thousands',
      ];
      final placesFil = [
        'isahan',
        'sampuan',
        'sandaan',
        'libuhan',
        'sampung libuhan',
      ];
      final working =
          '${'?' * math.max(0, '${a * b}'.length - suffix.length)}$suffix';
      steps.add(
        _step(
          '$digit × $b${incoming == 0 ? '' : ' + $incoming'} = $value',
          'In the ${placesEn[math.min(column, 4)]} column, write ${value % 10}.${carry > 0 ? ' Carry $carry to the next column.' : ' There is no carry.'}',
          'Sa ${placesFil[math.min(column, 4)]}, isulat ang ${value % 10}.${carry > 0 ? ' Dalhin ang $carry sa susunod na puwesto.' : ' Walang dala.'}',
          working: working,
        ),
      );
      column++;
    }
    if (carry > 0) {
      steps.add(
        _step(
          '$carry',
          'Write the remaining carry $carry on the left.',
          'Isulat ang natirang dala na $carry sa kaliwa.',
          working: '$carry$suffix',
        ),
      );
    }
    steps.add(
      _step(
        '$a × $b = ${a * b}',
        'Read the completed product.',
        'Basahin ang nabuong produkto.',
        working: '${a * b}',
      ),
    );
    return steps;
  }

  static List<HintStep> _missingDigit(SessionItem item) {
    final a = item.a!;
    final b = item.b!;
    final mask = item.masked!;
    final known = int.parse(mask.replaceFirst('_', '0'));
    final place = math.pow(10, mask.length - mask.indexOf('_') - 1).toInt();
    final difference = a * b - known * b;
    return [
      _step(
        '$known × $b = ${known * b}',
        'Replace the missing digit with 0 to find the known part of the product.',
        'Palitan muna ng 0 ang nawawalang digit upang makuha ang alam na bahagi ng produkto.',
      ),
      _step(
        '${a * b} − ${known * b} = $difference',
        'Subtract the known part from the target product.',
        'Ibawas ang alam na bahagi mula sa target na produkto.',
      ),
      _step(
        '$place × $b = ${place * b}',
        'Each 1 in the missing place adds ${place * b} to the product.',
        'Bawat 1 sa nawawalang puwesto ay nagdaragdag ng ${place * b} sa produkto.',
      ),
      _step(
        '$difference ÷ ${place * b} = ${item.answer}',
        'This gives the missing digit: ${item.answer}.',
        'Ito ang nawawalang digit: ${item.answer}.',
      ),
      _step(
        '$a × $b = ${a * b}',
        'Put ${item.answer} back into $mask and check the whole product.',
        'Ibalik ang ${item.answer} sa $mask at suriin ang buong produkto.',
      ),
    ];
  }

  static List<HintStep> _addition(int a, int b) {
    final steps = <HintStep>[];
    var x = a;
    var y = b;
    var carry = 0;
    var suffix = '';
    while (x > 0 || y > 0 || carry > 0) {
      final left = x % 10;
      final right = y % 10;
      final sum = left + right + carry;
      suffix = '${sum % 10}$suffix';
      steps.add(
        _step(
          '$left + $right${carry > 0 ? ' + $carry' : ''} = $sum',
          'Add this column. Write ${sum % 10}${sum >= 10 ? ' and carry ${sum ~/ 10}' : '; no carry is needed'}.',
          'Idagdag ang puwestong ito. Isulat ang ${sum % 10}${sum >= 10 ? ' at dalhin ang ${sum ~/ 10}' : '; walang dala'}.',
          working:
              '${'?' * math.max(0, '${a + b}'.length - suffix.length)}$suffix',
        ),
      );
      carry = sum ~/ 10;
      x ~/= 10;
      y ~/= 10;
    }
    steps.add(
      _step(
        '$a + $b = ${a + b}',
        'Read the completed sum.',
        'Basahin ang nabuong kabuuan.',
        working: '${a + b}',
      ),
    );
    return steps;
  }

  static List<HintStep> _lattice(int a, int b) {
    final top = '$a'.split('').map(int.parse).toList();
    final side = '$b'.split('').map(int.parse).toList();
    final steps = <HintStep>[];
    for (var row = 0; row < side.length; row++) {
      for (var col = 0; col < top.length; col++) {
        final value = top[col] * side[row];
        steps.add(
          HintStep(
            '${top[col]} × ${side[row]} = $value',
            LessonText(
              'Box ${row + 1}, ${col + 1}: put ${value ~/ 10} above the diagonal and ${value % 10} below it.',
              'Kahon ${row + 1}, ${col + 1}: ilagay ang ${value ~/ 10} sa itaas ng pahilis at ${value % 10} sa ibaba.',
            ),
            latticeA: a,
            latticeB: b,
            revealedBoxes: row * top.length + col + 1,
          ),
        );
      }
    }
    final sums = List.filled(top.length + side.length, 0);
    for (var row = 0; row < side.length; row++) {
      for (var col = 0; col < top.length; col++) {
        final value = side[side.length - 1 - row] * top[top.length - 1 - col];
        sums[row + col] += value % 10;
        sums[row + col + 1] += value ~/ 10;
      }
    }
    var carry = 0;
    for (var diagonal = 0; diagonal < sums.length; diagonal++) {
      final value = sums[diagonal] + carry;
      steps.add(
        HintStep(
          '${sums[diagonal]} + $carry = $value',
          LessonText(
            'Diagonal ${diagonal + 1}, starting at the bottom right: write ${value % 10}, carry ${value ~/ 10}.',
            'Pahilis ${diagonal + 1}, mula sa kanang ibaba: isulat ang ${value % 10}, dalhin ang ${value ~/ 10}.',
          ),
          latticeA: a,
          latticeB: b,
          revealedBoxes: top.length * side.length,
          diagonal: diagonal,
        ),
      );
      carry = value ~/ 10;
    }
    steps.add(
      HintStep(
        '$a × $b = ${a * b}',
        const LessonText(
          'Read the diagonal digits from left to right. Ignore a leading zero.',
          'Basahin ang mga digit mula kaliwa pakanan. Huwag isama ang sero sa unahan.',
        ),
        latticeA: a,
        latticeB: b,
        revealedBoxes: top.length * side.length,
      ),
    );
    return steps;
  }

  static List<HintStep> _concept(SessionItem item) {
    final prompt = item.prompt.en;
    final pairs = RegExp(r'(\d+)\s*×\s*(\d+)')
        .allMatches(prompt)
        .map((m) => (int.parse(m[1]!), int.parse(m[2]!)))
        .toList();
    final missing = RegExp(r'(\d+)\s*×\s*\?\s*=\s*(\d+)').firstMatch(prompt);
    if (missing != null) {
      return [..._groups(item.answer, int.parse(missing[1]!)), _answer(item)];
    }
    final mixed = RegExp(r'^(\d+)\s*×\s*(\d+)\s*\+\s*(\d+)').firstMatch(prompt);
    if (mixed != null) {
      final a = int.parse(mixed[1]!);
      final b = int.parse(mixed[2]!);
      final extra = int.parse(mixed[3]!);
      return [
        _step('$a × $b = ${a * b}', 'Multiply first.', 'Iparami muna.'),
        _step(
          '${a * b} + $extra = ${item.answer}',
          'Now add $extra.',
          'Ngayon, idagdag ang $extra.',
        ),
      ];
    }
    final addition = RegExp(r'^(\d+)\s*\+\s*(\d+)').firstMatch(prompt);
    if (addition != null) {
      final a = int.parse(addition[1]!);
      final b = int.parse(addition[2]!);
      return _addition(a, b);
    }
    final placeValue = RegExp(r'value of (\d) in (\d+)').firstMatch(prompt);
    if (placeValue != null) {
      final digit = int.parse(placeValue[1]!);
      return [
        _step(
          placeValue[2]!,
          'Find the position of $digit, counting from the right: ones, tens, hundreds, thousands.',
          'Hanapin ang puwesto ng $digit mula sa kanan: isahan, sampuan, sandaan, libuhan.',
        ),
        _step(
          '$digit × ${item.answer ~/ digit} = ${item.answer}',
          'Multiply the digit by its place value.',
          'Iparami ang digit sa halaga ng puwesto nito.',
        ),
      ];
    }
    final tens = RegExp(r'tens (?:are in|digit in) (\d+)').firstMatch(prompt);
    if (tens != null) {
      final n = int.parse(tens[1]!);
      return [
        _step(
          '$n = ${n ~/ 10 * 10} + ${n % 10}',
          'Separate tens and ones.',
          'Paghiwalayin ang sampuan at isahan.',
        ),
        _step(
          '${n ~/ 10} × 10 = ${n ~/ 10 * 10}',
          'There are ${n ~/ 10} tens.',
          'May ${n ~/ 10} na sampuan.',
        ),
        _answer(item),
      ];
    }
    if (prompt.contains('ones equal') && item.answer == 1) {
      return [
        _step(
          '10 × 1 = 10',
          'Group ten ones together.',
          'Pagsama-samahin ang sampung isahan.',
        ),
        _step(
          '1 × 10 = 10',
          'Ten ones make one ten.',
          'Ang sampung isahan ay isang sampuan.',
        ),
        _answer(item),
      ];
    }
    if (pairs.isNotEmpty) {
      final (a, b) = pairs.first;
      if (prompt.contains('partial product')) {
        final m =
            prompt.contains('tens partial') || prompt.contains('second partial')
            ? b ~/ 10 * 10
            : b % 10;
        return [
          _step(
            '$b = ${b ~/ 10 * 10} + ${b % 10}',
            'Choose only the requested part of the multiplier.',
            'Piliin lamang ang hinihinging bahagi ng multiplier.',
          ),
          ..._product(a, m),
        ];
      }
      if (prompt.contains('carried')) {
        final (x, y) = pairs.last;
        return [
          _step(
            '$x × $y = ${x * y}',
            'Multiply the digits in the current column.',
            'Iparami ang mga digit sa kasalukuyang puwesto.',
          ),
          _step(
            '${x * y} = ${x * y ~/ 10 * 10} + ${x * y % 10}',
            'Write ${x * y % 10} and carry ${item.answer}.',
            'Isulat ang ${x * y % 10} at dalhin ang ${item.answer}.',
          ),
          _answer(item),
        ];
      }
      if (prompt.contains('which digit first')) {
        return [
          _step(
            '$b = ${b ~/ 10 * 10} + ${b % 10}',
            'Start with the ones digit, ${b % 10}.',
            'Unahin ang digit sa isahan, ${b % 10}.',
          ),
          _answer(item),
        ];
      }
      if (prompt.contains('grid boxes')) {
        return [
          _step(
            '${'$a'.length} × ${'$b'.length} = ${item.answer}',
            'Use one column per top digit and one row per side digit.',
            'Gumamit ng isang kolum bawat digit sa itaas at isang hanay bawat digit sa gilid.',
          ),
        ];
      }
      final box = RegExp(r'top digit (\d), side digit (\d)').firstMatch(prompt);
      if (box != null) return _groups(int.parse(box[1]!), int.parse(box[2]!));
      if (prompt.contains('carrying')) {
        return [
          for (final (x, y) in pairs) ...[
            _step(
              '$x × $y = ${x * y}',
              'Check each digit product. A total of 10 or more needs carrying.',
              'Suriin ang produkto ng bawat digit. Kailangan ng dala kapag 10 o higit.',
            ),
            ..._product(x, y, forceColumns: true),
          ],
          _answer(item),
        ];
      }
      if (prompt.contains('Which') && pairs.length > 1) {
        return [
          for (var i = 0; i < pairs.length; i++)
            _step(
              '${pairs[i].$1} × ${pairs[i].$2} = ${pairs[i].$1 * pairs[i].$2}',
              'Choice ${i + 1}: compare this product with the target number.',
              'Pagpipilian ${i + 1}: ihambing ang produkto sa target na bilang.',
            ),
          _answer(item),
        ];
      }
      if (prompt.contains('Estimate') || prompt.contains('About how')) {
        final rounded = RegExp(
          r'(\d+)\s*×\s*(\d+)',
        ).allMatches('${item.prompt.en} ${item.hint.en}').last;
        final x = int.parse(rounded[1]!);
        final y = int.parse(rounded[2]!);
        return [
          _step(
            '$a × $b ≈ $x × $y',
            'Round the factors as shown in the hint.',
            'I-round ang mga factor gaya ng ipinakita sa pahiwatig.',
          ),
          ..._product(x, y),
        ];
      }
    }
    final skip = RegExp(
      r'(?:by|adds) (\d+)',
    ).firstMatch('${item.prompt.en} ${item.hint.en}');
    if (skip != null) {
      final size = int.parse(skip[1]!);
      if (size > 0 && item.answer % size == 0 && item.answer ~/ size <= 12) {
        return _groups(item.answer ~/ size, size);
      }
    }
    return [
      HintStep('', item.hint),
      HintStep('${item.answer}', item.explanation),
    ];
  }
}
