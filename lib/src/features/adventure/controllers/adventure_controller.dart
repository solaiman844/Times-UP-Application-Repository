import 'package:flutter/foundation.dart';

import '../../../core/services/storage_service.dart';

class AdventureController extends ChangeNotifier {
  AdventureController({LearningStore? store})
    : store = store ?? LearningStore.instance;

  final LearningStore store;

  int get highestUnlocked => store.adventureHighestUnlocked;
  bool isUnlocked(int level) => store.adventureUnlocked(level);
  int starsFor(int level) => store.adventureStarsFor(level);

  Future<void> completeLevel(int level, int stars) async {
    await store.completeAdventureLevel(level, stars);
    notifyListeners();
  }
}
