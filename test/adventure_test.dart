import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:math_world/src/core/services/storage_service.dart';
import 'package:math_world/src/features/adventure/controllers/adventure_controller.dart';
import 'package:math_world/src/features/adventure/models/adventure_level.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await LearningStore.instance.initialize();
    await LearningStore.instance.switchLearner('adventure-test');
  });

  test('Adventure defines 40 levels across all four map themes', () {
    final levels = AdventureLevel.all;
    expect(levels, hasLength(40));
    expect(levels.first.season, AdventureSeason.day);
    expect(levels[5].season, AdventureSeason.day);
    expect(levels[10].season, AdventureSeason.fall);
    expect(levels[20].season, AdventureSeason.night);
    expect(levels[30].season, AdventureSeason.snow);
    expect(AdventureChapter.all, hasLength(4));
    expect(AdventureChapter.all.every((chapter) => chapter.lastLevel - chapter.firstLevel == 9), true);
  });

  test('Completing a level saves best stars and unlocks the next level', () async {
    final controller = AdventureController();
    expect(controller.isUnlocked(1), true);
    expect(controller.isUnlocked(2), false);

    await controller.completeLevel(1, 2);
    expect(controller.starsFor(1), 2);
    expect(controller.isUnlocked(2), true);

    await controller.completeLevel(1, 1);
    expect(controller.starsFor(1), 2);
  });
}
