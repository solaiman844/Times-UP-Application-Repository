import 'package:flutter/material.dart';
import '../../core/constants/asset_paths.dart';
import 'fruit_image.dart';

// A short entrance animation keeps pages lively without an endless ticker.
class GameBackground extends StatelessWidget {
  const GameBackground({super.key, this.accent = Colors.blue});
  final Color accent;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            AssetPaths.background,
            fit: BoxFit.cover,
            cacheWidth: 1440,
            errorBuilder: (context, error, stackTrace) =>
                const ColoredBox(color: Color(0xFF9CDCF5)),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  accent.withValues(alpha: .15),
                  Colors.white.withValues(alpha: .08),
                  Colors.green.withValues(alpha: .18),
                ],
              ),
            ),
          ),
          Positioned(
            left: -12,
            bottom: 8,
            child: _FruitEntrance(asset: AssetPaths.fruits[0], angle: -.2),
          ),
          Positioned(
            right: -8,
            top: 30,
            child: _FruitEntrance(asset: AssetPaths.fruits[1], angle: .2),
          ),
          Positioned(
            right: 6,
            bottom: 95,
            child: _FruitEntrance(asset: AssetPaths.fruits[10], angle: .12),
          ),
        ],
      ),
    ),
  );
}

class _FruitEntrance extends StatelessWidget {
  const _FruitEntrance({required this.asset, required this.angle});
  final String asset;
  final double angle;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(
      begin: MediaQuery.disableAnimationsOf(context) ? 1 : .7,
      end: 1,
    ),
    duration: const Duration(milliseconds: 650),
    curve: Curves.easeOutBack,
    builder: (context, value, child) =>
        Transform.scale(scale: value, child: child),
    child: Transform.rotate(
      angle: angle,
      child: FruitImage(asset: asset, size: 86),
    ),
  );
}
