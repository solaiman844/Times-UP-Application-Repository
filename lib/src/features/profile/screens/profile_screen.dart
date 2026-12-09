import 'package:flutter/material.dart';

import '../../../core/services/audio_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../shared/widgets/moving_background.dart';
import '../../achievements/screens/achievements_screen.dart';
import 'mistake_review_screen.dart';
import 'student_status_screen.dart';
import 'sync_data_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});
  static const purple = Color(0xFF7658D9);
  static const deepPurple = Color(0xFF5238AA);

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      children: [
        const Positioned.fill(child: MovingBackground()),
        SafeArea(
          child: AnimatedBuilder(
            animation: LearningStore.instance,
            builder: (context, _) {
              final store = LearningStore.instance;
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 540),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                    child: Column(
                      children: [
                        _TopBar(
                          onBack: AudioService.tap(
                            () => Navigator.maybePop(context),
                          )!,
                        ),
                        const SizedBox(height: 22),
                        _ProfileHeader(
                          name: store.studentName.trim().isEmpty
                              ? store.learner
                              : store.studentName,
                        ),
                        const SizedBox(height: 20),
                        _StatsPanel(
                          stars: store.stars,
                          streak: store.streak,
                          answered: store.responses.length,
                        ),
                        const SizedBox(height: 16),
                        _PracticePrompt(answered: store.responses.length),
                        const SizedBox(height: 16),
                        _ProfileActions(
                          onStatus: () =>
                              _open(context, const StudentStatusScreen()),
                          onReview: () =>
                              _open(context, const MistakeReviewScreen()),
                          onAchievements: () =>
                              _open(context, const AchievementsScreen()),
                          onSync: () => _open(context, const SyncDataScreen()),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );

  static void _open(BuildContext context, Widget screen) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onBack});
  final VoidCallback onBack;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      _RoundButton(icon: Icons.arrow_back_rounded, onTap: onBack),
      const SizedBox(width: 14),
      const Expanded(
        child: Text(
          'MY PROFILE',
          style: TextStyle(
            color: Colors.white,
            fontSize: 25,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.2,
            shadows: [Shadow(color: Colors.black45, offset: Offset(0, 3))],
          ),
        ),
      ),
    ],
  );
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.name});
  final String name;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFC7B5FF), ProfileScreen.purple],
      ),
      borderRadius: BorderRadius.circular(28),
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: const [
        BoxShadow(
          color: Color(0x995238AA),
          offset: Offset(0, 7),
          blurRadius: 0,
        ),
        BoxShadow(
          color: Color(0x42000000),
          offset: Offset(0, 10),
          blurRadius: 14,
        ),
      ],
    ),
    child: Column(
      children: [
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .92),
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFEFEBFF), width: 5),
            boxShadow: const [
              BoxShadow(color: Color(0x4D352271), blurRadius: 8),
            ],
          ),
          child: const Icon(
            Icons.face_rounded,
            size: 68,
            color: ProfileScreen.purple,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.w900,
            shadows: [Shadow(color: Color(0x55000000), offset: Offset(0, 2))],
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Math adventurer',
          style: TextStyle(
            color: Color(0xFFF5F1FF),
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _StatsPanel extends StatelessWidget {
  const _StatsPanel({
    required this.stars,
    required this.streak,
    required this.answered,
  });
  final int stars, streak, answered;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFFAFCFF).withValues(alpha: .96),
      borderRadius: BorderRadius.circular(25),
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: const [
        BoxShadow(
          color: Color(0x470D466B),
          blurRadius: 14,
          offset: Offset(0, 7),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(7, 2, 7, 12),
          child: Text(
            'YOUR SCOREBOARD',
            style: TextStyle(
              color: Color(0xFF24465E),
              fontSize: 17,
              fontWeight: FontWeight.w900,
              letterSpacing: .7,
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: _StatTile(
                icon: Icons.star_rounded,
                value: '$stars',
                label: 'STARS',
                color: const Color(0xFFFFB52E),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatTile(
                icon: Icons.local_fire_department_rounded,
                value: '$streak',
                label: 'DAY STREAK',
                color: const Color(0xFFFF7043),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatTile(
                icon: Icons.check_circle_rounded,
                value: '$answered',
                label: 'ANSWERED',
                color: const Color(0xFF39B87C),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });
  final IconData icon;
  final String value, label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    height: 130,
    padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: color.withValues(alpha: .32)),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Icon(icon, color: color, size: 34),
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFF24465E),
            fontSize: 28,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFF537084),
            fontSize: 10,
            fontWeight: FontWeight.w900,
            letterSpacing: .35,
          ),
        ),
      ],
    ),
  );
}

class _PracticePrompt extends StatelessWidget {
  const _PracticePrompt({required this.answered});
  final int answered;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: const Color(0xFFE0F6FF).withValues(alpha: .96),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: Colors.white, width: 2),
    ),
    child: Row(
      children: [
        const Icon(
          Icons.emoji_events_rounded,
          size: 39,
          color: Color(0xFFFFA928),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Text(
            answered == 0
                ? 'Your math adventure starts now!'
                : 'Every answer makes you stronger!',
            style: const TextStyle(
              color: Color(0xFF24465E),
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    ),
  );
}

class _ProfileActions extends StatelessWidget {
  const _ProfileActions({
    required this.onStatus,
    required this.onReview,
    required this.onAchievements,
    required this.onSync,
  });
  final VoidCallback onStatus, onReview, onAchievements, onSync;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          Expanded(
            child: _ActionButton(
              icon: Icons.insights_rounded,
              label: 'STATUS',
              color: const Color(0xFF5A9FE8),
              onTap: onStatus,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _ActionButton(
              icon: Icons.replay_rounded,
              label: 'REVIEW\nMISTAKES',
              color: const Color(0xFFFF835D),
              onTap: onReview,
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: _ActionButton(
              icon: Icons.workspace_premium_rounded,
              label: 'ACHIEVEMENTS',
              color: const Color(0xFFFFB52E),
              onTap: onAchievements,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _ActionButton(
              icon: Icons.sync_rounded,
              label: 'SYNC DATA',
              color: const Color(0xFF46BA8B),
              onTap: onSync,
            ),
          ),
        ],
      ),
    ],
  );
}

class _ActionButton extends StatefulWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton> {
  bool pressed = false;

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: pressed ? .96 : 1,
    duration: const Duration(milliseconds: 110),
    child: Material(
      color: Colors.transparent,
      child: Ink(
        height: 105,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(Colors.white, widget.color, .55)!,
              widget.color,
            ],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: [
            BoxShadow(
              color: widget.color.withValues(alpha: .75),
              offset: const Offset(0, 5),
              blurRadius: 0,
            ),
          ],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onHighlightChanged: (value) => setState(() => pressed = value),
          onTap: AudioService.tap(widget.onTap),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(widget.icon, color: Colors.white, size: 34),
                const SizedBox(height: 6),
                Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                    letterSpacing: .4,
                    shadows: [
                      Shadow(color: Colors.black26, offset: Offset(0, 1)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: Ink(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .94),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x47000000),
            offset: Offset(0, 4),
            blurRadius: 0,
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onTap,
        child: Icon(icon, color: ProfileScreen.deepPurple, size: 27),
      ),
    ),
  );
}
