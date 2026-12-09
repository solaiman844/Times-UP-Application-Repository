import 'package:flutter/material.dart';
import '../../../core/services/storage_service.dart';
import '../../../shared/widgets/game_card.dart';
import 'practice_screen.dart';

class LevelSelectionScreen extends StatelessWidget {
  const LevelSelectionScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final store = LearningStore.instance;
    const names = [
      'Times tables',
      '3–4 digits × 1 digit',
      '2 digits × 2 digits',
      '3 digits × 2 digits',
    ];
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => LearningPage(
        title: 'Your learning path',
        children: [
          const Text(
            'Earn 8 out of 10 without hints in BOTH sets to unlock the next level. Your latest 10 practice answers count.',
            style: TextStyle(fontSize: 18),
          ),
          const SizedBox(height: 16),
          for (int level = 1; level <= 4; level++) ...[
            Text(
              'Level $level · ${names[level - 1]}',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            for (final regroup in [false, true])
              ActivityCard(
                title: regroup ? 'With regrouping' : 'Without regrouping',
                subtitle: store.masteredSet(level, regroup)
                    ? 'Mastered! Keep growing.'
                    : 'A two-minute round',
                icon: store.masteredSet(level, regroup)
                    ? Icons.verified
                    : Icons.school,
                color: store.masteredSet(level, regroup)
                    ? Colors.green
                    : Colors.blue,
                onTap: store.unlocked(level)
                    ? () => openActivity(
                        context,
                        PracticeScreen(level: level, regrouping: regroup),
                      )
                    : null,
              ),
          ],
        ],
      ),
    );
  }
}
