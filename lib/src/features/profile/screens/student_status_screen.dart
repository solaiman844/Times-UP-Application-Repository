import 'package:flutter/material.dart';

import '../../../core/services/storage_service.dart';
import '../../../shared/widgets/game_card.dart';

class StudentStatusScreen extends StatelessWidget {
  const StudentStatusScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: LearningStore.instance,
    builder: (context, _) {
      final store = LearningStore.instance;
      final responses = store.responses;
      final correct = responses.where((response) => response.correct).length;
      final mistakes = responses.length - correct;
      final accuracy = responses.isEmpty ? 0.0 : correct / responses.length;
      final activities = store.sessionProgress.values.fold<int>(
        0,
        (total, value) => total + value,
      );

      return LearningPage(
        title: 'My status',
        accent: const Color(0xFF5A9FE8),
        children: [
          const Icon(
            Icons.insights_rounded,
            size: 76,
            color: Color(0xFF397FC9),
          ),
          Text(
            store.learner,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 18),
          _AccuracyCard(
            accuracy: accuracy,
            correct: correct,
            mistakes: mistakes,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _StatusTile(
                  icon: Icons.star_rounded,
                  value: '${store.stars}',
                  label: 'Stars',
                  color: const Color(0xFFFFB52E),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatusTile(
                  icon: Icons.local_fire_department_rounded,
                  value: '${store.streak}',
                  label: 'Day streak',
                  color: const Color(0xFFFF7043),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Text(
            'LEARNING PROGRESS',
            style: TextStyle(
              color: Color(0xFF24465E),
              fontSize: 17,
              fontWeight: FontWeight.w900,
              letterSpacing: .7,
            ),
          ),
          const SizedBox(height: 10),
          _ProgressRow(
            icon: Icons.layers_rounded,
            title: 'Practice level',
            value: 'Level ${store.highestUnlocked} of 4',
            progress: store.highestUnlocked / 4,
            color: const Color(0xFF7658D9),
          ),
          _ProgressRow(
            icon: Icons.map_rounded,
            title: 'Adventure map',
            value: '${store.adventureHighestUnlocked - 1} of 40 cleared',
            progress: (store.adventureHighestUnlocked - 1) / 40,
            color: const Color(0xFF39B87C),
          ),
          _ProgressRow(
            icon: Icons.school_rounded,
            title: 'Session activities',
            value: '$activities of 40 completed',
            progress: activities / 40,
            color: const Color(0xFF5A9FE8),
          ),
        ],
      );
    },
  );
}

class _AccuracyCard extends StatelessWidget {
  const _AccuracyCard({
    required this.accuracy,
    required this.correct,
    required this.mistakes,
  });
  final double accuracy;
  final int correct;
  final int mistakes;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: const Color(0xFFE7F4FF),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0xFFB7DEFF)),
    ),
    child: Column(
      children: [
        Text(
          '${(accuracy * 100).round()}%',
          style: const TextStyle(
            color: Color(0xFF397FC9),
            fontSize: 42,
            fontWeight: FontWeight.w900,
          ),
        ),
        const Text('Overall accuracy', style: TextStyle(fontSize: 16)),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LinearProgressIndicator(
            value: accuracy,
            minHeight: 12,
            backgroundColor: Colors.white,
            color: const Color(0xFF5A9FE8),
          ),
        ),
        const SizedBox(height: 12),
        Text('$correct correct  •  $mistakes to review'),
      ],
    ),
  );
}

class _StatusTile extends StatelessWidget {
  const _StatusTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });
  final IconData icon;
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: color.withValues(alpha: .35)),
    ),
    child: Column(
      children: [
        Icon(icon, color: color, size: 32),
        Text(
          value,
          style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
        ),
        Text(label, textAlign: TextAlign.center),
      ],
    ),
  );
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.progress,
    required this.color,
  });
  final IconData icon;
  final String title;
  final String value;
  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    color: color.withValues(alpha: .08),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(icon, color: color, size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(value),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress.clamp(0, 1),
                    minHeight: 8,
                    backgroundColor: Colors.white,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
