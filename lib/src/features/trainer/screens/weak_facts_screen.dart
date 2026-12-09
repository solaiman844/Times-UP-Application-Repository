import '../../../core/services/audio_service.dart';
import 'package:flutter/material.dart';
import '../../../core/services/storage_service.dart';
import '../../../shared/widgets/game_card.dart';
import '../../leveled_practice/screens/practice_screen.dart';

class WeakFactsScreen extends StatelessWidget {
  const WeakFactsScreen({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: LearningStore.instance,
    builder: (context, _) {
      final facts = LearningStore.instance.weakFacts;
      return LearningPage(
        title: 'Tricky facts garden',
        children: [
          const Icon(Icons.local_florist, size: 80, color: Colors.green),
          Text(
            facts.isEmpty
                ? 'No tricky facts yet. Try a starting check or a table round!'
                : 'A little practice helps these facts grow.',
            style: const TextStyle(fontSize: 22),
          ),
          Wrap(
            spacing: 8,
            children: facts
                .take(12)
                .map((q) => Chip(label: Text(q.label)))
                .toList(),
          ),
          FilledButton(
            onPressed: AudioService.tap(
              () => openActivity(context, const PracticeScreen(mode: 'weak')),
            ),
            child: Text(
              facts.isEmpty ? 'Explore facts' : 'Practice tricky facts',
            ),
          ),
        ],
      );
    },
  );
}
