/// Rules shared by every curriculum Play challenge (not the diagnostic check).
class PlayChallenge {
  static int secondsPerQuestion(int session) => switch (session) {
    1 => 20,
    2 => 15,
    3 => 30,
    4 => 150,
    5 => 50,
    6 => 60,
    _ => 120,
  };

  static int requiredCorrect(int count) => (count * .8).ceil();

  static String motive({
    required bool correct,
    required int streak,
    required int index,
    int? given,
    required int expected,
    bool numeric = true,
  }) {
    if (correct) {
      const rewards = ['good', 'great', 'very_good', 'awesome', 'excellent'];
      return rewards[(streak - 1).clamp(0, rewards.length - 1)];
    }
    if (numeric &&
        given != null &&
        (given - expected).abs() > 0 &&
        (given - expected).abs() <= 10) {
      return index.isEven ? 'motive_almost' : 'motive_nice_try';
    }
    return ['motive_opss', 'motive_try_again', 'motive_keep_going'][index % 3];
  }
}
