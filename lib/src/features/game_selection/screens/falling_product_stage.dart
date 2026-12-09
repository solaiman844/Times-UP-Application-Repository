import 'package:flutter/material.dart';
import '../models/session_curriculum.dart';
import 'session_widgets.dart';

/// Falling equation uses the same deadline as the question's timer.
class FallingProductStage extends StatelessWidget {
  const FallingProductStage({
    super.key,
    required this.item,
    required this.language,
    required this.checked,
    required this.remaining,
    required this.timeLimit,
    this.fill = false,
  });
  final SessionItem item;
  final LessonLanguage language;
  final bool checked;
  final int remaining, timeLimit;
  final bool fill;

  @override
  Widget build(BuildContext context) {
    final danger = remaining <= 5;
    final color = danger ? const Color(0xFFEE6262) : const Color(0xFF22B774);
    final board = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x8837689A), Color(0xAA18365F)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0x99FFFFFF), width: 3),
        boxShadow: const [
          BoxShadow(color: Color(0x55204D76), offset: Offset(0, 5)),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => TweenAnimationBuilder<double>(
          duration: Duration(milliseconds: checked ? 0 : 700),
          tween: Tween(
            begin: 0,
            end: (1 - remaining / timeLimit).clamp(0.0, 1.0),
          ),
          builder: (context, fraction, child) => Stack(
            children: [
              Positioned(
                left: 10,
                right: 10,
                top:
                    8 +
                    fraction *
                        (constraints.maxHeight - 110).clamp(
                          0.0,
                          double.infinity,
                        ),
                child: SizedBox(
                  height: 90,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: ProductDisplay(
                      item: item,
                      vertical: false,
                      reveal: checked,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 14,
                right: 14,
                bottom: 8,
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(6),
                    boxShadow: const [
                      BoxShadow(color: Colors.black45, blurRadius: 4),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (fill) return board;
    return Column(
      children: [
        Text(
          translate(
            language,
            'Catch the answer before it lands!',
            'Sagutin bago ito lumapag!',
          ),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        SizedBox(height: 230, child: board),
        const SizedBox(height: 18),
      ],
    );
  }
}
