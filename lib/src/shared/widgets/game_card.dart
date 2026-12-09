import '../../core/services/audio_service.dart';
import 'package:flutter/material.dart';
import 'animated_background.dart';
import 'fruit_image.dart';

class LearningPage extends StatelessWidget {
  const LearningPage({
    super.key,
    required this.title,
    required this.children,
    this.accent = Colors.blue,
  });
  final String title;
  final List<Widget> children;
  final Color accent;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFBCE7FA),
    appBar: AppBar(
      leading: Navigator.canPop(context)
          ? BackButton(
              onPressed: AudioService.tap(() => Navigator.maybePop(context)),
            )
          : null,
      title: Text(title),
      backgroundColor: Color.lerp(Colors.white, accent, .18),
      foregroundColor: const Color(0xFF17354C),
    ),
    body: Stack(
      children: [
        Positioned.fill(child: GameBackground(accent: accent)),
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 650),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 16,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .94),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x260D466B),
                        blurRadius: 16,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: children,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class ActivityCard extends StatelessWidget {
  const ActivityCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.color = Colors.blue,
    this.fruitAsset,
  });
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback? onTap;
  final Color color;
  final String? fruitAsset;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Card(
      color: Color.lerp(Colors.white, color, .09),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: color.withValues(alpha: .25)),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 16,
        ),
        minVerticalPadding: 16,
        leading: fruitAsset == null
            ? Icon(icon, color: color, size: 32)
            : FruitImage(asset: fruitAsset!),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
        ),
        subtitle: Text(subtitle),
        trailing: Icon(
          onTap == null ? Icons.lock : Icons.chevron_right,
          color: color,
        ),
        onTap: AudioService.tap(onTap),
      ),
    ),
  );
}

void openActivity(BuildContext context, Widget screen) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
}
