import '../../../core/constants/asset_paths.dart';
import 'package:flutter/material.dart';
import '../../../core/services/storage_service.dart';
import '../../../shared/widgets/game_card.dart';
import '../../leveled_practice/screens/practice_screen.dart';
import '../../leveled_practice/screens/level_selection_screen.dart';
import '../../trainer/screens/times_table_screen.dart';
import '../../trainer/screens/weak_facts_screen.dart';
import '../../solver/screens/step_by_step_screen.dart';
import '../../solver/screens/area_model_screen.dart';
import '../../achievements/screens/achievements_screen.dart';
import '../../teacher/screens/teacher_dashboard_screen.dart';

class LearningScreen extends StatelessWidget {
  const LearningScreen({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: LearningStore.instance,
    builder: (context, _) {
      final store = LearningStore.instance;
      return LearningPage(
        title: 'Learning garden',
        accent: Colors.green,
        children: [
          Text(
            'Hello, ${store.learner}!',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          Text(
            store.assessment('pretest').isEmpty
                ? 'Start with a short check. It is okay not to know yet!'
                : 'Suggested starting level: ${store.startingLevel} · ⭐ ${store.stars}',
            style: const TextStyle(fontSize: 18),
          ),
          const SizedBox(height: 16),
          ActivityCard(
            title: 'Starting check',
            subtitle: '12 questions · discover your starting point',
            icon: Icons.explore,
            fruitAsset: AssetPaths.fruits[2],
            color: Colors.teal,
            onTap: () =>
                openActivity(context, const PracticeScreen(mode: 'pretest')),
          ),
          ActivityCard(
            title: 'Times table trainer',
            subtitle: '1–12 · fruits, counting and patterns',
            icon: Icons.apps,
            fruitAsset: AssetPaths.fruits[0],
            color: Colors.pink,
            onTap: () => openActivity(context, const TimesTableScreen()),
          ),
          ActivityCard(
            title: 'Tricky facts',
            subtitle: 'Practice the facts you are still learning',
            icon: Icons.local_florist,
            fruitAsset: AssetPaths.fruits[10],
            color: Colors.orange,
            onTap: () => openActivity(context, const WeakFactsScreen()),
          ),
          ActivityCard(
            title: 'Leveled practice',
            subtitle: 'Four levels · grow at your pace',
            icon: Icons.stairs,
            fruitAsset: AssetPaths.fruits[4],
            color: Colors.purple,
            onTap: () => openActivity(context, const LevelSelectionScreen()),
          ),
          ActivityCard(
            title: 'Solve it together',
            subtitle: 'Colorful steps and regrouping',
            icon: Icons.lightbulb,
            onTap: () => openActivity(context, const StepByStepScreen()),
          ),
          ActivityCard(
            title: 'Box model',
            subtitle: 'See why multiplication works',
            icon: Icons.grid_on,
            onTap: () => openActivity(context, const AreaModelScreen()),
          ),
          ActivityCard(
            title: 'Progress check',
            subtitle: '12 questions · see what you have learned',
            icon: Icons.fact_check,
            onTap: () =>
                openActivity(context, const PracticeScreen(mode: 'posttest')),
          ),
          ActivityCard(
            title: 'My rewards',
            subtitle: 'Stars, badges and your little friend',
            icon: Icons.pets,
            onTap: () => openActivity(context, const AchievementsScreen()),
          ),
          ActivityCard(
            title: 'For teachers',
            subtitle: 'Learner IDs, progress and offline CSV export',
            icon: Icons.insights,
            onTap: () => openActivity(context, const TeacherDashboardScreen()),
          ),
        ],
      );
    },
  );
}
