import '../../../core/services/audio_service.dart';
import '../../../shared/widgets/image_number.dart';
import 'package:flutter/material.dart';
import '../../../shared/widgets/game_card.dart';
import '../../leveled_practice/screens/practice_screen.dart';

class TimesTableScreen extends StatelessWidget {
  const TimesTableScreen({super.key});
  @override
  Widget build(BuildContext context) => LearningPage(
    title: 'Pick a times table',
    children: [
      const Text(
        'Two minutes to explore! Use hints for skip-counting and fruit arrays.',
        style: TextStyle(fontSize: 20),
      ),
      const SizedBox(height: 16),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (int table = 1; table <= 12; table++)
            SizedBox(
              width: 88,
              height: 64,
              child: FilledButton.tonal(
                onPressed: AudioService.tap(
                  () => openActivity(
                    context,
                    PracticeScreen(mode: 'trainer', table: table),
                  ),
                ),
                child: ImageNumber('× $table', height: 36),
              ),
            ),
        ],
      ),
      const SizedBox(height: 20),
      const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Pattern tricks\n× 2: double it\n× 4: double, then double again\n× 5: half of × 10\n× 9: × 10, then subtract one group\n× 12: × 10 plus × 2',
            style: TextStyle(fontSize: 20),
          ),
        ),
      ),
    ],
  );
}
