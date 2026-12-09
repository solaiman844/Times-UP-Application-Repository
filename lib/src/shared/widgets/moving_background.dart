import 'package:flutter/material.dart';
import '../../core/services/graphics_settings.dart';

class MovingBackground extends StatefulWidget {
  const MovingBackground({super.key});

  @override
  State<MovingBackground> createState() => _MovingBackgroundState();
}

class _MovingBackgroundState extends State<MovingBackground>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );

    // Continuously move right and then left.
    GraphicsSettings.quality.addListener(_updateMotion);
    _updateMotion();
  }

  void _updateMotion() {
    if (GraphicsSettings.quality.value == 'Low') {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    GraphicsSettings.quality.removeListener(_updateMotion);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
        final screenHeight = constraints.maxHeight;

        // Extra image width allows movement without
        // exposing empty space.
        final extraWidth = screenWidth * 0.30;

        return ClipRect(
          child: AnimatedBuilder(
            animation: _controller,

            builder: (context, child) {
              // Start left, move right, and return left.
              final position = -extraWidth + (extraWidth * _controller.value);

              return Stack(
                children: [
                  Positioned(
                    left: position,
                    top: 0,

                    width: screenWidth + extraWidth,
                    height: screenHeight,

                    child: Image.asset(
                      'assets/images/backgrounds/back.png',
                      fit: BoxFit.cover,
                      filterQuality: switch (GraphicsSettings.quality.value) {
                        'Low' => FilterQuality.low,
                        'High' => FilterQuality.high,
                        _ => FilterQuality.medium,
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}
