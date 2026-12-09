/// The language used by the offline tutorial copy.
enum TutorialLanguage { english, filipino }

/// The learning strategy introduced by a tutorial stage.
enum TutorialStageKind {
  equalGroups,
  objectCounting,
  skipCounting,
  arrays,
  cartoonNumbers,
  learningHints,
  mixedPractice,
  completion,
}

/// The interaction that must be completed before a learner can continue.
enum TutorialInteraction {
  tapEveryGroup,
  countObjects,
  chooseNextCount,
  tapEveryRow,
  chooseAnswer,
  requestEveryHint,
  completePractice,
  chooseNextStep,
}

/// A short piece of bundled English and Filipino tutorial text.
class TutorialCopy {
  const TutorialCopy({required this.english, required this.filipino});

  final String english;
  final String filipino;

  String inLanguage(TutorialLanguage language) =>
      language == TutorialLanguage.filipino ? filipino : english;
}

/// One progressive lesson in the first-time learner tutorial.
///
/// Factors follow the consistent meaning `groups × objectsPerGroup`. Stages
/// without one fixed example, such as mixed practice and completion, use zero
/// for both factors.
class TutorialStage {
  const TutorialStage({
    required this.number,
    required this.kind,
    required this.interaction,
    required this.title,
    required this.prompt,
    required this.explanation,
    required this.groups,
    required this.objectsPerGroup,
    this.answerChoices = const [],
    this.hints = const [],
  }) : assert(number >= 1 && number <= totalStageCount),
       assert(groups >= 0),
       assert(objectsPerGroup >= 0),
       assert(
         (groups == 0 && objectsPerGroup == 0) ||
             (groups > 0 && objectsPerGroup > 0),
       );

  static const totalStageCount = 8;

  final int number;
  final TutorialStageKind kind;
  final TutorialInteraction interaction;
  final TutorialCopy title;
  final TutorialCopy prompt;
  final TutorialCopy explanation;
  final int groups;
  final int objectsPerGroup;
  final List<int> answerChoices;
  final List<TutorialCopy> hints;

  bool get hasFixedExample => groups > 0 && objectsPerGroup > 0;
  int get answer => groups * objectsPerGroup;

  List<int> get skipCounts => hasFixedExample
      ? List<int>.generate(groups, (index) => (index + 1) * objectsPerGroup)
      : const [];

  String get multiplicationSentence =>
      hasFixedExample ? '$groups × $objectsPerGroup = $answer' : '';

  String get repeatedAdditionSentence {
    if (!hasFixedExample) return '';
    final addends = List<String>.filled(groups, '$objectsPerGroup').join(' + ');
    return '$addends = $answer';
  }

  static const stages = <TutorialStage>[
    TutorialStage(
      number: 1,
      kind: TutorialStageKind.equalGroups,
      interaction: TutorialInteraction.tapEveryGroup,
      title: TutorialCopy(
        english: 'What Is Multiplication?',
        filipino: 'Ano ang Multiplication?',
      ),
      prompt: TutorialCopy(
        english: 'Tap each basket. How many apples are there altogether?',
        filipino: 'Pindutin ang bawat basket. Ilang mansanas lahat?',
      ),
      explanation: TutorialCopy(
        english: 'Three groups of four make twelve!',
        filipino: 'Ang tatlong grupo ng tig-apat ay labindalawa!',
      ),
      groups: 3,
      objectsPerGroup: 4,
    ),
    TutorialStage(
      number: 2,
      kind: TutorialStageKind.objectCounting,
      interaction: TutorialInteraction.countObjects,
      title: TutorialCopy(
        english: "Let's Count Together!",
        filipino: 'Magbilang Tayo!',
      ),
      prompt: TutorialCopy(
        english: 'Count four groups with two objects in every group.',
        filipino: 'Bilangin ang apat na grupo na may tig-dalawang bagay.',
      ),
      explanation: TutorialCopy(
        english: 'Two added four times is eight.',
        filipino: 'Ang dalawang inulit nang apat na beses ay walo.',
      ),
      groups: 4,
      objectsPerGroup: 2,
      answerChoices: [6, 8, 10],
    ),
    TutorialStage(
      number: 3,
      kind: TutorialStageKind.skipCounting,
      interaction: TutorialInteraction.chooseNextCount,
      title: TutorialCopy(
        english: "Let's Count Faster!",
        filipino: 'Bumilang Tayo nang Mas Mabilis!',
      ),
      prompt: TutorialCopy(
        english: 'Count by threes: 3, 6, 9. What comes next?',
        filipino: 'Bumilang nang tatlo: 3, 6, 9. Ano ang kasunod?',
      ),
      explanation: TutorialCopy(
        english: 'Counting by threes helps us multiply!',
        filipino: 'Ang pagbilang nang tatlo ay tumutulong sa multiplication!',
      ),
      groups: 4,
      objectsPerGroup: 3,
      answerChoices: [10, 12, 15],
    ),
    TutorialStage(
      number: 4,
      kind: TutorialStageKind.arrays,
      interaction: TutorialInteraction.tapEveryRow,
      title: TutorialCopy(
        english: 'Multiply with Pictures!',
        filipino: 'Mag-multiply Gamit ang Larawan!',
      ),
      prompt: TutorialCopy(
        english: 'Tap and count three rows of four objects.',
        filipino: 'Pindutin at bilangin ang tatlong hanay na may tig-apat.',
      ),
      explanation: TutorialCopy(
        english: 'Three rows of four objects make twelve.',
        filipino: 'Ang tatlong hanay ng tig-apat ay labindalawa.',
      ),
      groups: 3,
      objectsPerGroup: 4,
    ),
    TutorialStage(
      number: 5,
      kind: TutorialStageKind.cartoonNumbers,
      interaction: TutorialInteraction.chooseAnswer,
      title: TutorialCopy(
        english: 'Meet the Numbers!',
        filipino: 'Kilalanin ang mga Numero!',
      ),
      prompt: TutorialCopy(
        english: 'Choose the answer to 3 × 4.',
        filipino: 'Piliin ang sagot sa 3 × 4.',
      ),
      explanation: TutorialCopy(
        english: 'Great work! Three groups of four equal twelve.',
        filipino: 'Mahusay! Ang tatlong grupo ng apat ay labindalawa.',
      ),
      groups: 3,
      objectsPerGroup: 4,
      answerChoices: [8, 12, 16],
    ),
    TutorialStage(
      number: 6,
      kind: TutorialStageKind.learningHints,
      interaction: TutorialInteraction.requestEveryHint,
      title: TutorialCopy(
        english: 'Need a Little Help?',
        filipino: 'Kailangan ng Kaunting Tulong?',
      ),
      prompt: TutorialCopy(
        english: 'Try all three hints. Hints do not cost a life here.',
        filipino: 'Subukan ang tatlong hint. Walang bawas na buhay dito.',
      ),
      explanation: TutorialCopy(
        english: 'Hints show the same multiplication in different ways.',
        filipino: 'Ipinapakita ng hints ang multiplication sa iba’t ibang paraan.',
      ),
      groups: 3,
      objectsPerGroup: 4,
      hints: [
        TutorialCopy(
          english: 'Look at three equal groups with four objects in each.',
          filipino: 'Tingnan ang tatlong grupo na may tig-apat na bagay.',
        ),
        TutorialCopy(
          english: 'Skip count by four: 4, 8, 12.',
          filipino: 'Bumilang nang apat: 4, 8, 12.',
        ),
        TutorialCopy(
          english: 'Three groups of four: 3 × 4 = 12.',
          filipino: 'Tatlong grupo ng apat: 3 × 4 = 12.',
        ),
      ],
    ),
    TutorialStage(
      number: 7,
      kind: TutorialStageKind.mixedPractice,
      interaction: TutorialInteraction.completePractice,
      title: TutorialCopy(
        english: "Let's Try It!",
        filipino: 'Subukan Natin!',
      ),
      prompt: TutorialCopy(
        english: 'Use pictures, equal groups, and skip counting to answer.',
        filipino: 'Gamitin ang larawan, pantay na grupo, at skip counting.',
      ),
      explanation: TutorialCopy(
        english: 'Take your time. You may repeat any activity.',
        filipino: 'Huwag magmadali. Maaari mong ulitin ang bawat gawain.',
      ),
      groups: 0,
      objectsPerGroup: 0,
    ),
    TutorialStage(
      number: 8,
      kind: TutorialStageKind.completion,
      interaction: TutorialInteraction.chooseNextStep,
      title: TutorialCopy(
        english: 'Amazing Work!',
        filipino: 'Napakahusay!',
      ),
      prompt: TutorialCopy(
        english: 'You are ready to multiply!',
        filipino: 'Handa ka nang mag-multiply!',
      ),
      explanation: TutorialCopy(
        english: 'Start learning or replay the tutorial whenever you like.',
        filipino: 'Magsimula o ulitin ang tutorial anumang oras.',
      ),
      groups: 0,
      objectsPerGroup: 0,
    ),
  ];

  static TutorialStage byNumber(int number) {
    if (number < 1 || number > totalStageCount) {
      throw RangeError.range(number, 1, totalStageCount, 'number');
    }
    return stages[number - 1];
  }
}
