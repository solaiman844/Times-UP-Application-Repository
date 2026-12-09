import 'package:flutter/material.dart';

/// A brief, non-interactive reward above the game, independent of scrolling.
class MotiveBurst extends StatefulWidget {
  const MotiveBurst({super.key, required this.asset, required this.imageKey});

  final String asset;
  final Key imageKey;

  @override
  State<MotiveBurst> createState() => _MotiveBurstState();
}

class _MotiveBurstState extends State<MotiveBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..forward();

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: SafeArea(
      child: Align(
        alignment: const Alignment(0, -.3),
        child: AnimatedBuilder(
          animation: _animation,
          builder: (context, child) {
            if (_animation.isCompleted) return const SizedBox.shrink();
            final progress = _animation.value;
            final pop = Curves.easeOutBack.transform(
              (progress / .3).clamp(0.0, 1.0),
            );
            final fade = ((progress - .65) / .35).clamp(0.0, 1.0);
            return Opacity(
              opacity: 1 - fade,
              child: Transform.translate(
                offset: Offset(0, -18 * progress),
                child: Transform.scale(scale: .65 + .35 * pop, child: child),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Image.asset(
              'assets/images/motive/${widget.asset}.png',
              key: widget.imageKey,
              width: 320,
              height: 160,
              fit: BoxFit.contain,
              semanticLabel: widget.asset
                  .replaceFirst('motive_', '')
                  .replaceAll('_', ' '),
            ),
          ),
        ),
      ),
    ),
  );
}
