import 'package:flutter/material.dart';

class FruitImage extends StatelessWidget {
  const FruitImage({super.key, required this.asset, this.size = 48});
  final String asset;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    asset,
    width: size,
    height: size,
    fit: BoxFit.contain,
    cacheWidth: 144,
    excludeFromSemantics: true,
    errorBuilder: (context, error, stackTrace) => SizedBox(
      width: size,
      height: size,
      child: const Icon(Icons.local_florist, color: Colors.orange),
    ),
  );
}
