/// Content follows the revised banks in pedagogecal.txt.
class LessonText {
  const LessonText(this.en, this.fil);
  final String en;
  final String fil;
}

class SessionItem {
  const SessionItem({
    required this.prompt,
    required this.answer,
    required this.hint,
    required this.explanation,
    this.a,
    this.b,
    this.masked,
    this.choices,
  });
  final LessonText prompt;
  final int answer;
  final LessonText hint;
  final LessonText explanation;
  final int? a;
  final int? b;
  final String? masked;
  final List<int>? choices;

  Map<String, dynamic> toJson() => {
    'prompt': [prompt.en, prompt.fil],
    'answer': answer,
    'hint': [hint.en, hint.fil],
    'explanation': [explanation.en, explanation.fil],
    if (a != null) 'a': a,
    if (b != null) 'b': b,
    if (masked != null) 'masked': masked,
    if (choices != null) 'choices': choices,
  };

  factory SessionItem.fromJson(Map<String, dynamic> json) {
    LessonText text(String key) {
      final value = List<String>.from(json[key] as List);
      return LessonText(value[0], value[1]);
    }

    return SessionItem(
      prompt: text('prompt'),
      answer: json['answer'] as int,
      hint: text('hint'),
      explanation: text('explanation'),
      a: json['a'] as int?,
      b: json['b'] as int?,
      masked: json['masked'] as String?,
      choices: json['choices'] == null
          ? null
          : List<int>.from(json['choices'] as List),
    );
  }

  factory SessionItem.product(int a, int b, {String? masked, int? digit}) {
    final ones = a * (b % 10);
    final tens = a * (b ~/ 10) * 10;
    final steps = a <= 12 && b <= 12
        ? '${List.filled(a, '$b').join(' + ')} = ${a * b}. $a × $b = ${a * b}.'
        : b < 10
        ? '$a × $b = ${a * b}.'
        : '$a × ${b % 10} = $ones; $a × ${b ~/ 10 * 10} = $tens; $ones + $tens = ${a * b}.';
    return SessionItem(
      a: a,
      b: b,
      masked: masked,
      answer: digit ?? a * b,
      prompt: masked == null
          ? const LessonText(
              'Find the product.',
              'Hanapin ang sagot sa pagpaparami.',
            )
          : const LessonText(
              'Find the missing digit. Check the whole product.',
              'Hanapin ang nawawalang digit. Suriin ang buong sagot.',
            ),
      hint: LessonText(
        masked != null
            ? 'Test a digit using both partial products, then compare the sum with ${a * b}.'
            : a <= 12 && b <= 12
            ? 'Make $a equal groups of $b. Count by $b, $a times.'
            : b < 10
            ? 'Start at the ones. Multiply each digit by $b and add any carry from the column on the right.'
            : 'Multiply by ${b % 10} ones, then by ${b ~/ 10} tens. Keep the zero in the tens row.',
        masked != null
            ? 'Subukan ang digit sa dalawang bahagyang produkto at ihambing ang kabuuan sa ${a * b}.'
            : a <= 12 && b <= 12
            ? 'Bumuo ng $a na pangkat na tig-$b. Bumilang nang tig-$b nang $a na beses.'
            : b < 10
            ? 'Magsimula sa isahan. Iparami ang bawat digit sa $b at idagdag ang anumang dala mula sa kanan.'
            : 'Iparami muna sa ${b % 10} na isahan, saka sa ${b ~/ 10} na sampuan. Panatilihin ang sero sa ikalawang hanay.',
      ),
      explanation: LessonText(steps, steps),
    );
  }
}

class SessionCurriculum {
  /// Stable across rebuilds and language changes; advances only on a new item.
  static SessionItem learnPractice(int session, int index) {
    if (session == 1) {
      final a = 2 + index % 11;
      final b = 2 + (index * 3 + index ~/ 11) % 11;
      if (index % 3 == 1) {
        return SessionItem(
          prompt: LessonText(
            'Find the missing factor: $a × ? = ${a * b}',
            'Hanapin ang nawawalang factor: $a × ? = ${a * b}',
          ),
          answer: b,
          hint: LessonText(
            'Count in groups of $a until you reach ${a * b}.',
            'Bumilang nang tig-$a hanggang umabot sa ${a * b}.',
          ),
          explanation: LessonText('$a × $b = ${a * b}.', '$a × $b = ${a * b}.'),
        );
      }
      return SessionItem.product(a, b);
    }
    if (session == 2) {
      final b = 2 + index % 4;
      final largestDigit = 9 ~/ b;
      final ones = (index ~/ 4 + 1) % (largestDigit + 1);
      final tens = 1 + (index ~/ 3) % largestDigit;
      final hundreds = index % 3 == 2
          ? (1 + index ~/ 5 % largestDigit) * 100
          : 0;
      return SessionItem.product(hundreds + tens * 10 + ones, b);
    }
    if (session == 3) {
      return SessionItem.product(
        (2 + index * 7 % 27) * 10 + 4 + index % 6,
        3 + index % 6,
      );
    }
    if (session == 4) {
      return SessionItem.product(21 + index * 7 % 79, 12 + index * 3 % 77);
    }
    if (session == 5) {
      return SessionItem.product(213 + index * 137 % 9000, 2 + index % 8);
    }
    final a = session == 6 ? 124 + index * 173 % 9000 : 31 + index * 37 % 900;
    final b = 12 + index * 3 % 78;
    if (index % 3 != 0) {
      final ones = index % 3 == 1;
      final multiplier = ones ? b % 10 : b ~/ 10 * 10;
      return SessionItem(
        a: a,
        b: b,
        answer: a * multiplier,
        prompt: ones
            ? const LessonText(
                'Find the first partial product (multiply by the ones digit).',
                'Hanapin ang unang bahagyang produkto (iparami sa digit sa isahan).',
              )
            : const LessonText(
                'Find the second partial product (multiply by tens).',
                'Hanapin ang ikalawang bahagyang produkto (iparami sa sampuan).',
              ),
        hint: LessonText(
          'Use $a × $multiplier. ${ones ? 'Start with ones.' : 'Keep the placeholder zero.'}',
          'Gamitin ang $a × $multiplier. ${ones ? 'Unahin ang isahan.' : 'Panatilihin ang sero sa puwesto ng isahan.'}',
        ),
        explanation: LessonText(
          '$a × $multiplier = ${a * multiplier}.',
          '$a × $multiplier = ${a * multiplier}.',
        ),
      );
    }
    return SessionItem.product(a, b);
  }

  static LessonText gameTitle(int session) => switch (session) {
    1 => const LessonText('Table Quest', 'Pakikipagsapalaran sa Talahanayan'),
    2 => const LessonText('Carry or No Carry?', 'May Dala o Walang Dala?'),
    3 => const LessonText('Falling Numbers', 'Nahuhulog na mga Bilang'),
    4 => const LessonText('Square Method Challenge', 'Hamon sa Parisukat'),
    5 => const LessonText('Apple Tree Game', 'Palaguin ang Puno'),
    6 => const LessonText(
      'Find the Missing Number',
      'Hanapin ang Nawawalang Bilang',
    ),
    _ => const LessonText('Group Challenge', 'Pangkatang Hamon'),
  };
  static const order = [1, 2, 3, 4, 5, 6, 7, 8];
  static LessonText topic(int session) => switch (session) {
    1 => const LessonText(
      'Multiplication Table Explorer',
      'Tuklasin ang Talahanayan ng Pagpaparami',
    ),
    2 => const LessonText(
      'Multiplying Without Regrouping',
      'Pagpaparami na Walang Pagdadala',
    ),
    3 => const LessonText(
      'Multiplying With Regrouping',
      'Pagpaparami na May Pagdadala',
    ),
    4 => const LessonText('Square Method', 'Paraan ng Parisukat'),
    5 => const LessonText('3–4 Digits × 1 Digit', '3–4 na Digit × 1 Digit'),
    6 => const LessonText(
      'Partial Products & Missing Digits',
      'Bahagyang Produkto at Nawawalang Digit',
    ),
    _ => const LessonText(
      'Group Multiplication Workshop',
      'Pangkatang Pagsasanay sa Pagpaparami',
    ),
  };

  static LessonText badge(int session) => switch (session) {
    1 => const LessonText('Table Master', 'Dalubhasa sa Talahanayan'),
    2 => const LessonText('No-Carry Champion', 'Kampeon sa Walang Pagdadala'),
    3 => const LessonText('Regrouping Hero', 'Bayani sa Pagdadala'),
    4 => const LessonText('Square Method Star', 'Bituin ng Parisukat'),
    5 => const LessonText('Apple Tree Grower', 'Tagapagpalago ng Puno'),
    6 => const LessonText(
      'Missing Digit Master',
      'Dalubhasa sa Nawawalang Digit',
    ),
    _ => const LessonText(
      'Multiplication Masters',
      'Mga Dalubhasa sa Pagpaparami',
    ),
  };

  static List<SessionItem> products(List<(int, int)> pairs) => [
    for (final pair in pairs) SessionItem.product(pair.$1, pair.$2),
  ];

  static List<SessionItem> play(int session) => switch (session) {
    1 => products([
      (2, 7),
      (3, 8),
      (4, 6),
      (5, 9),
      (6, 8),
      (7, 9),
      (8, 7),
      (9, 9),
      (11, 8),
      (12, 7),
    ]),
    2 => products([
      (12, 3),
      (23, 3),
      (21, 4),
      (32, 3),
      (11, 5),
      (24, 2),
      (122, 3),
      (213, 3),
      (321, 3),
      (232, 3),
    ]),
    3 => products([
      (14, 5),
      (27, 3),
      (36, 4),
      (48, 2),
      (56, 3),
      (75, 4),
      (89, 5),
      (125, 6),
      (138, 4),
      (207, 8),
    ]),
    4 => products([(21, 32), (34, 12), (52, 43), (45, 26), (132, 24)]),
    5 => products([
      (426, 2),
      (314, 3),
      (527, 4),
      (638, 3),
      (746, 5),
      (1427, 4),
      (2584, 3),
      (3648, 5),
      (5276, 6),
      (8493, 7),
    ]),
    6 => [
      ...products([(124, 12), (235, 14), (246, 20), (315, 30)]),
      SessionItem.product(558, 15, masked: '5_8', digit: 5),
      SessionItem.product(602, 21, masked: '6_2', digit: 0),
      SessionItem.product(1295, 18, masked: '12_5', digit: 9),
      SessionItem.product(2446, 25, masked: '24_6', digit: 4),
      SessionItem.product(3108, 32, masked: '3_08', digit: 1),
      SessionItem.product(4587, 41, masked: '45_7', digit: 8),
    ],
    _ => group('hard'),
  };

  static List<SessionItem> group(String level) => products(switch (level) {
    'easy' => [
      (14, 14),
      (16, 13),
      (21, 13),
      (23, 12),
      (22, 13),
      (24, 12),
      (21, 14),
      (23, 13),
      (31, 12),
      (21, 18),
      (32, 12),
      (21, 21),
      (36, 16),
      (25, 25),
      (32, 21),
      (31, 22),
      (34, 21),
      (41, 21),
      (42, 21),
      (32, 31),
    ],
    'average' => [
      (57, 16),
      (68, 18),
      (78, 18),
      (38, 38),
      (123, 12),
      (75, 32),
      (65, 37),
      (135, 19),
      (222, 13),
      (101, 31),
      (211, 15),
      (101, 35),
      (301, 12),
      (122, 31),
      (137, 28),
      (203, 31),
      (183, 35),
      (301, 22),
      (233, 29),
      (445, 33),
    ],
    _ => [
      (211, 13),
      (111, 42),
      (221, 22),
      (501, 13),
      (401, 22),
      (397, 31),
      (432, 31),
      (532, 31),
      (294, 73),
      (339, 71),
      (335, 73),
      (474, 63),
      (658, 48),
      (425, 77),
      (491, 77),
      (486, 79),
      (714, 66),
      (819, 58),
      (829, 58),
      (812, 68),
    ],
  });

  static SessionItem check(
    String en,
    String fil,
    int answer,
    List<int> choices,
    String hintEn,
    String hintFil,
  ) => SessionItem(
    prompt: LessonText(en, fil),
    answer: answer,
    choices: choices,
    hint: LessonText(hintEn, hintFil),
    explanation: LessonText(hintEn, hintFil),
  );

  static List<SessionItem> diagnostic(int session) => switch (session) {
    1 => products([(3, 4), (5, 6), (7, 8), (9, 4), (12, 6)]),
    2 => [
      SessionItem.product(2, 4),
      check(
        'What is the value of 2 in 23?',
        'Ano ang halaga ng 2 sa 23?',
        20,
        [2, 3, 20, 200],
        'The digit 2 is in the tens place.',
        'Ang digit na 2 ay nasa sampuan.',
      ),
      SessionItem.product(3, 3),
      check(
        'Which product is 10 or more? 1: 2 × 4; 2: 3 × 3; 3: 4 × 5; 4: 1 × 6',
        'Aling produkto ang 10 o higit? 1: 2 × 4; 2: 3 × 3; 3: 4 × 5; 4: 1 × 6',
        3,
        [1, 2, 3, 4],
        'Multiply each pair and compare with 10.',
        'Iparami ang bawat pares at ihambing sa 10.',
      ),
      check(
        'How many tens are in 12?',
        'Ilang sampuan mayroon sa 12?',
        1,
        [0, 1, 2, 12],
        'Separate the tens and ones.',
        'Paghiwalayin ang sampuan at isahan.',
      ),
    ],
    3 => [
      SessionItem.product(4, 5),
      check(
        'Which needs carrying? 1: 12 × 3; 2: 14 × 5; 3: 21 × 4; 4: 11 × 6',
        'Alin ang may pagdadala? 1: 12 × 3; 2: 14 × 5; 3: 21 × 4; 4: 11 × 6',
        2,
        [1, 2, 3, 4],
        'Check whether a digit product reaches 10.',
        'Suriin kung ang produkto ng digit ay 10 o higit.',
      ),
      check(
        'How many tens are in 20?',
        'Ilang sampuan mayroon sa 20?',
        2,
        [0, 1, 2, 20],
        'Ten ones make one ten.',
        'Sampung isahan ay isang sampuan.',
      ),
      check(
        '10 ones equal how many tens?',
        'Ilang sampuan ang katumbas ng 10 isahan?',
        1,
        [0, 1, 2, 10],
        'Group ten ones together.',
        'Pagsama-samahin ang sampung isahan.',
      ),
      SessionItem.product(23, 3),
    ],
    4 => [
      SessionItem.product(3, 4),
      check(
        'Which is the tens digit in 12?',
        'Ano ang digit sa sampuan ng 12?',
        1,
        [1, 2, 12, 0],
        'The tens digit is left of the ones.',
        'Nasa kaliwa ng isahan ang sampuan.',
      ),
      check(
        '9 + 4 = ?',
        '9 + 4 = ?',
        13,
        [12, 13, 14, 15],
        'Make 10 first, then add what remains.',
        'Bumuo muna ng 10, saka idagdag ang natira.',
      ),
      check(
        'How many tens are in 09?',
        'Ilang sampuan mayroon sa 09?',
        0,
        [0, 1, 9, 90],
        'Read the digit to the left of the ones.',
        'Basahin ang digit sa kaliwa ng isahan.',
      ),
      check(
        'How many tens are in 31?',
        'Ilang sampuan mayroon sa 31?',
        3,
        [1, 3, 13, 31],
        'Separate tens from ones.',
        'Paghiwalayin ang sampuan at isahan.',
      ),
    ],
    5 => [
      SessionItem.product(5, 9),
      check(
        '7 × 9 + 4 = ?',
        '7 × 9 + 4 = ?',
        67,
        [63, 65, 67, 70],
        'Multiply first, then add the carry.',
        'Iparami muna, saka idagdag ang dala.',
      ),
      check(
        '5 × 9 = 45. Which digit is carried?',
        '5 × 9 = 45. Anong digit ang dadalhin?',
        4,
        [0, 4, 5, 9],
        'Write the ones and carry the tens.',
        'Isulat ang isahan at dalhin ang sampuan.',
      ),
      check(
        'What is the value of 6 in 4619?',
        'Ano ang halaga ng 6 sa 4619?',
        600,
        [6, 60, 600, 6000],
        'Locate the hundreds column.',
        'Hanapin ang sandaan.',
      ),
      SessionItem.product(300, 8),
    ],
    6 => [
      SessionItem.product(238, 4),
      SessionItem.product(46, 10),
      check(
        '48 × 23: multiply 48 by which digit first?',
        '48 × 23: sa aling digit unang ipaparami ang 48?',
        3,
        [2, 3, 4, 8],
        'Start with the ones digit of the multiplier.',
        'Magsimula sa isahan ng multiplier.',
      ),
      check(
        '3240 + 648 = ?',
        '3240 + 648 = ?',
        3888,
        [3788, 3888, 3898, 3988],
        'Align the ones, tens, hundreds, and thousands.',
        'Ihanay ang isahan, sampuan, sandaan at libuhan.',
      ),
      check(
        'How many tens are in 19?',
        'Ilang sampuan mayroon sa 19?',
        1,
        [1, 9, 10, 19],
        'Separate 19 into tens and ones.',
        'Hatiin ang 19 sa sampuan at isahan.',
      ),
    ],
    _ => [
      SessionItem.product(31, 12),
      SessionItem.product(24, 15),
      check(
        'First partial product of 48 × 23?',
        'Unang bahagyang produkto ng 48 × 23?',
        144,
        [96, 144, 960, 1104],
        'Multiply 48 by the ones digit 3.',
        'Iparami ang 48 sa digit na 3 sa isahan.',
      ),
      check(
        'Which is over 1000? 1: 12 × 20; 2: 30 × 30; 3: 21 × 31; 4: 45 × 25',
        'Alin ang higit sa 1000? 1: 12 × 20; 2: 30 × 30; 3: 21 × 31; 4: 45 × 25',
        4,
        [1, 2, 3, 4],
        'Estimate each product.',
        'Tantiyahin ang bawat produkto.',
      ),
      check(
        'About how much is 312 × 29?',
        'Humigit-kumulang magkano ang 312 × 29?',
        9000,
        [900, 9000, 90000, 6000],
        'Round to 300 × 30.',
        'I-round sa 300 × 30.',
      ),
    ],
  };

  static (int, int) example(int session) => switch (session) {
    1 => (3, 4),
    2 => (23, 3),
    3 => (14, 5),
    4 => (23, 12),
    5 => (675, 9),
    6 => (675, 19),
    _ => (24, 12),
  };

  static List<LessonText> lesson(int session) => switch (session) {
    1 => [
      const LessonText(
        'Multiplication means equal groups. Three groups of four contain twelve objects.',
        'Ang pagpaparami ay magkakapantay na pangkat. Ang tatlong pangkat na tig-aapat ay may labindalawang bagay.',
      ),
    ],
    2 => [
      const LessonText(
        'No carrying is needed when every digit product is less than 10.',
        'Walang pagdadala kung mas mababa sa 10 ang bawat produkto ng digit.',
      ),
      const LessonText(
        'Multiply the ones: 3 × 3 = 9. Write 9 in the ones column.',
        'Iparami ang isahan: 3 × 3 = 9. Isulat ang 9 sa isahan.',
      ),
      const LessonText(
        'Multiply the tens: 2 × 3 = 6 tens. The product is 69.',
        'Iparami ang sampuan: 2 × 3 = 6 na sampuan. Ang produkto ay 69.',
      ),
      const LessonText(
        'Estimate: 23 is near 20. 20 × 3 = 60, so 69 is reasonable.',
        'Tantiyahin: malapit ang 23 sa 20. 20 × 3 = 60 kaya makatuwiran ang 69.',
      ),
    ],
    3 => [
      const LessonText(
        'Regroup when a digit product reaches 10. Ten ones make one ten.',
        'Magdala kapag 10 o higit ang produkto ng digit. Sampung isahan ay isang sampuan.',
      ),
      const LessonText(
        '4 × 5 = 20. Write 0 in the ones column and carry 2 tens.',
        '4 × 5 = 20. Isulat ang 0 sa isahan at dalhin ang 2 sa sampuan.',
      ),
      const LessonText(
        '1 × 5 = 5 tens. Add the carried 2: 5 + 2 = 7 tens. The answer is 70.',
        '1 × 5 = 5 na sampuan. Idagdag ang dalang 2: 5 + 2 = 7 na sampuan. Ang sagot ay 70.',
      ),
      const LessonText(
        'Check by adding 14 five times: 14 + 14 + 14 + 14 + 14 = 70.',
        'Suriin: 14 + 14 + 14 + 14 + 14 = 70.',
      ),
    ],
    4 => [
      const LessonText(
        'Put the digits 2, 3 across the top and 1, 2 down the side. Split every box diagonally.',
        'Ilagay ang 2, 3 sa itaas at 1, 2 sa gilid. Hatiin nang pahilis ang bawat kahon.',
      ),
      const LessonText(
        'Fill boxes: 02, 03, 04, 06. Tens go above the diagonal; ones go below.',
        'Punan ang mga kahon: 02, 03, 04, 06. Nasa itaas ng pahilis ang sampuan at nasa ibaba ang isahan.',
      ),
      const LessonText(
        'Add diagonals from the lower right. For 23 × 12, the digits are 6, 7, 2, 0. Carry if a diagonal reaches 10.',
        'Idagdag ang pahilis mula sa kanang ibaba. Para sa 23 × 12, ang mga digit ay 6, 7, 2, 0. Magdala kapag 10 o higit.',
      ),
      const LessonText(
        'Read 276. Check with partial products: 46 + 230 = 276.',
        'Basahin ang 276. Suriin gamit ang bahagyang produkto: 46 + 230 = 276.',
      ),
    ],
    5 => [
      const LessonText(
        'Write 675 above × 9. Align the ones and work from right to left.',
        'Isulat ang 675 sa itaas ng × 9. Ihanay ang isahan at magsimula sa kanan.',
      ),
      const LessonText(
        '5 × 9 = 45: write 5, carry 4. 7 × 9 + 4 = 67: write 7, carry 6. 6 × 9 + 6 = 60. Product: 6075.',
        '5 × 9 = 45: isulat ang 5, dalhin ang 4. 7 × 9 + 4 = 67: isulat ang 7, dalhin ang 6. 6 × 9 + 6 = 60. Produkto: 6075.',
      ),
      const LessonText(
        'Use the same steps for four digits: 1248 × 3 = 3744. Include zero columns; never skip them.',
        'Gamitin din sa apat na digit: 1248 × 3 = 3744. Huwag laktawan ang hanay na may sero.',
      ),
      const LessonText(
        'Estimate: 700 × 9 = 6300, close to 6075. Estimation checks the size of an answer.',
        'Tantiyahin: 700 × 9 = 6300, malapit sa 6075. Sinusuri ng pagtatantiya ang laki ng sagot.',
      ),
    ],
    6 => [
      const LessonText(
        'Split 19 into 9 ones and 1 ten. Multiply 675 by each part.',
        'Hatiin ang 19 sa 9 na isahan at 1 sampuan. Iparami ang 675 sa bawat bahagi.',
      ),
      const LessonText(
        'First partial product: 675 × 9 = 6075.',
        'Unang bahagyang produkto: 675 × 9 = 6075.',
      ),
      const LessonText(
        'Second partial product: 675 × 10 = 6750. The zero holds the ones place.',
        'Ikalawang bahagyang produkto: 675 × 10 = 6750. Pinananatili ng sero ang puwesto ng isahan.',
      ),
      const LessonText(
        'Add: 6075 + 6750 = 12825. Missing digit example: 11_ × 12 = 1368; 114 × 12 = 1368, so the digit is 4.',
        'Idagdag: 6075 + 6750 = 12825. Halimbawa: 11_ × 12 = 1368; 114 × 12 = 1368 kaya 4 ang nawawalang digit.',
      ),
    ],
    _ => [
      const LessonText(
        'Work together: Reader reads; Solver multiplies; Checker estimates; Recorder enters. Rotate roles every five items. Multiply ones, multiply tens with a placeholder zero, then add. Listen respectfully and agree before checking.',
        'Magtulungan: babasahin ng Tagabasa; magpaparami ang Tagalutas; magtatantiya ang Tagasuri; magtatala ang Tagatala. Magpalitan bawat limang tanong. Iparami sa isahan, saka sa sampuan na may sero, at idagdag. Makinig nang magalang at magkasundo bago suriin.',
      ),
    ],
  };
}
