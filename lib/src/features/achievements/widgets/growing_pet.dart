import 'package:flutter/material.dart';

class GrowingPet extends StatelessWidget {
  const GrowingPet({super.key, required this.stars});
  final int stars;
  @override
  Widget build(BuildContext context) {
    final stage = stars >= 50
        ? 2
        : stars >= 10
        ? 1
        : 0;
    return Column(
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: .6, end: 1),
          duration: const Duration(milliseconds: 700),
          curve: Curves.elasticOut,
          builder: (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: Icon(
            [Icons.egg_alt, Icons.pets, Icons.cruelty_free][stage],
            size: 100 + stage * 15.0,
            color: Colors.deepOrange,
          ),
        ),
        Text(
          ['A little egg', 'Your little buddy', 'Your growing friend'][stage],
          style: const TextStyle(fontSize: 24),
        ),
        Text(
          stage == 0
              ? '${10 - stars} more stars to hatch!'
              : stage == 1
              ? '${50 - stars} more stars to grow!'
              : 'Keep learning together!',
        ),
      ],
    );
  }
}
