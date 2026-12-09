import 'package:flutter/material.dart';

import '../../../core/services/storage_service.dart';
import '../../../shared/widgets/menu_page.dart';
import '../widgets/growing_pet.dart';

class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: LearningStore.instance,
    builder: (context, _) {
      final store = LearningStore.instance;
      final badges = <_BadgeData>[
        _BadgeData(
          title: 'FIRST STEPS',
          description: 'Answer your first multiplication problem.',
          earned: store.attempts.isNotEmpty,
          color: const Color(0xFF3989EC),
          icon: Icons.rocket_launch_rounded,
        ),
        _BadgeData(
          title: 'TEN BRIGHT STARS',
          description: 'Earn 10 stars from correct answers without hints.',
          earned: store.stars >= 10,
          color: const Color(0xFFFFB229),
          icon: Icons.star_rounded,
        ),
        _BadgeData(
          title: 'THREE-DAY EXPLORER',
          description: 'Keep learning for a three-day streak.',
          earned: store.streak >= 3,
          color: const Color(0xFFFF7038),
          icon: Icons.local_fire_department_rounded,
        ),
        _BadgeData(
          title: 'TABLE CHAMPION',
          description: 'Master both practice sets in Level 1.',
          earned: store.masteredSet(1, false) && store.masteredSet(1, true),
          color: const Color(0xFF22B774),
          icon: Icons.emoji_events_rounded,
        ),
        _BadgeData(
          title: 'FIFTY-STAR FRIEND',
          description: 'Collect 50 stars and grow your learning buddy.',
          earned: store.stars >= 50,
          color: const Color(0xFF7658D9),
          icon: Icons.auto_awesome_rounded,
        ),
      ];
      final earned = badges.where((badge) => badge.earned).length;
      return MenuPage(
        title: 'MY ACHIEVEMENTS',
        children: [
          MenuPanel(
            color: const Color(0xFFFFB229),
            child: Column(
              children: [
                GrowingPet(stars: store.stars),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _Counter(
                      value: '${store.stars}',
                      label: 'STARS',
                      color: const Color(0xFFFFB229),
                      icon: Icons.star_rounded,
                    ),
                    _Counter(
                      value: '${store.streak}',
                      label: 'DAY STREAK',
                      color: const Color(0xFFFF7038),
                      icon: Icons.local_fire_department_rounded,
                    ),
                    _Counter(
                      value: '$earned/${badges.length}',
                      label: 'BADGES',
                      color: const Color(0xFF7658D9),
                      icon: Icons.workspace_premium_rounded,
                    ),
                  ],
                ),
              ],
            ),
          ),
          MenuPanel(
            color: const Color(0xFF3989EC),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'REWARD COLLECTION',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Earn stars from correct answers without hints. Every effort helps your buddy grow!',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                for (final badge in badges) _AchievementBadge(data: badge),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _BadgeData {
  const _BadgeData({
    required this.title,
    required this.description,
    required this.earned,
    required this.color,
    required this.icon,
  });

  final String title, description;
  final bool earned;
  final Color color;
  final IconData icon;
}

class _Counter extends StatelessWidget {
  const _Counter({
    required this.value,
    required this.label,
    required this.color,
    required this.icon,
  });

  final String value, label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 142,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: color, width: 2),
      boxShadow: [BoxShadow(color: color, offset: const Offset(0, 5))],
    ),
    child: Row(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: color,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _AchievementBadge extends StatelessWidget {
  const _AchievementBadge({required this.data});

  final _BadgeData data;

  @override
  Widget build(BuildContext context) {
    final color = data.earned ? data.color : const Color(0xFF9AA8B5);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color.lerp(Colors.white, color, .12)!,
            Color.lerp(Colors.white, color, .28)!,
          ],
        ),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: .75),
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
            ),
            child: Icon(
              data.earned ? data.icon : Icons.lock_rounded,
              color: Colors.white,
              size: 31,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(data.description),
                const SizedBox(height: 4),
                Text(
                  data.earned ? 'EARNED!' : 'KEEP EXPLORING',
                  style: TextStyle(color: color, fontWeight: FontWeight.w900),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
