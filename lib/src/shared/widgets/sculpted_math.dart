import 'package:flutter/material.dart';

import '../../core/services/audio_service.dart';

/// Rounded math glyphs drawn from paths, independent of device fonts.
class SculptedMathText extends StatelessWidget {
  const SculptedMathText(
    this.value, {
    super.key,
    this.height = 88,
    required this.colors,
    this.depth = 5,
  });

  final String value;
  final double height;
  final List<Color> colors;
  final double depth;

  @override
  Widget build(BuildContext context) {
    final units = value
        .split('')
        .fold<double>(0, (width, char) => width + (char == ' ' ? 22 : 60));
    return Semantics(
      label: value,
      child: SizedBox(
        width: units * height / 90,
        height: height,
        child: CustomPaint(painter: _MathGlyphPainter(value, colors, depth)),
      ),
    );
  }
}

class _MathGlyphPainter extends CustomPainter {
  const _MathGlyphPainter(this.value, this.colors, this.depth);
  final String value;
  final List<Color> colors;
  final double depth;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.height / 90);
    for (final char in value.split('')) {
      if (char == ' ') {
        canvas.translate(22, 0);
        continue;
      }
      final path = _glyph(char);
      final bounds = const Rect.fromLTWH(0, 0, 60, 90);
      final dark = Color.lerp(colors.last, Colors.black, .32)!;
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = char == '×' || char == '=' ? 11 : 14
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      if (depth > 0) {
        canvas.drawPath(
          path.shift(Offset(0, depth + 3)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke.strokeWidth + 2
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = const Color(0x40102B4D)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
        );
        for (var layer = depth.ceil(); layer >= 1; layer--) {
          canvas.drawPath(
            path.shift(Offset(0, layer.toDouble())),
            stroke..color = dark,
          );
        }
      }
      canvas.drawPath(path, stroke..color = dark);
      final face = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke.strokeWidth - 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
          stops: const [0, .42, 1],
        ).createShader(bounds);
      // The light band is clipped to the glyph's face, like a polished bevel.
      canvas.saveLayer(bounds.inflate(8), Paint());
      canvas.drawPath(path, face);
      canvas.drawRect(
        bounds,
        Paint()
          ..blendMode = BlendMode.srcATop
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xCFFFFFFF), Color(0x00FFFFFF), Color(0x00FFFFFF)],
            stops: [0, .32, 1],
          ).createShader(bounds),
      );
      canvas.restore();
      canvas.translate(60, 0);
    }
    canvas.restore();
  }

  Path _glyph(String char) {
    final p = Path();
    switch (char) {
      case '0':
        p.addOval(const Rect.fromLTRB(13, 14, 47, 72));
      case '1':
        p.moveTo(17, 26);
        p.lineTo(31, 15);
        p.lineTo(31, 72);
      case '2':
        p.moveTo(13, 29);
        p.cubicTo(14, 9, 47, 7, 48, 28);
        p.cubicTo(49, 40, 27, 51, 13, 71);
        p.lineTo(48, 71);
      case '3':
        p.moveTo(14, 19);
        p.cubicTo(28, 7, 49, 14, 46, 30);
        p.cubicTo(44, 40, 34, 43, 27, 43);
        p.cubicTo(53, 40, 55, 72, 30, 73);
        p.cubicTo(23, 73, 16, 70, 12, 65);
      case '4':
        p.moveTo(37, 15);
        p.lineTo(12, 52);
        p.lineTo(49, 52);
        p.moveTo(40, 15);
        p.lineTo(40, 73);
      case '5':
        p.moveTo(47, 15);
        p.lineTo(16, 15);
        p.lineTo(14, 40);
        p.cubicTo(24, 33, 48, 33, 48, 54);
        p.cubicTo(49, 77, 22, 80, 12, 65);
      case '6':
        p.moveTo(43, 15);
        p.cubicTo(15, 10, 6, 45, 15, 64);
        p.cubicTo(24, 84, 53, 73, 47, 52);
        p.cubicTo(42, 33, 14, 38, 13, 55);
      case '7':
        p.moveTo(12, 15);
        p.lineTo(49, 15);
        p.lineTo(23, 73);
      case '8':
        p.addOval(const Rect.fromLTRB(15, 13, 45, 41));
        p.addOval(const Rect.fromLTRB(12, 41, 48, 73));
      case '9':
        p.moveTo(46, 33);
        p.cubicTo(46, 9, 12, 9, 12, 31);
        p.cubicTo(12, 52, 46, 53, 47, 31);
        p.cubicTo(52, 52, 41, 76, 18, 73);
      case '?':
        p.moveTo(13, 27);
        p.cubicTo(16, 8, 48, 8, 48, 28);
        p.cubicTo(48, 41, 31, 40, 31, 53);
        p.moveTo(31, 72);
        p.lineTo(31, 72.5);
      case '×':
        p.moveTo(17, 31);
        p.lineTo(43, 57);
        p.moveTo(43, 31);
        p.lineTo(17, 57);
      case '=':
        p.moveTo(15, 35);
        p.lineTo(45, 35);
        p.moveTo(15, 53);
        p.lineTo(45, 53);
      case '_':
        p.moveTo(13, 72);
        p.lineTo(47, 72);
    }
    return p;
  }

  @override
  bool shouldRepaint(_MathGlyphPainter oldDelegate) =>
      value != oldDelegate.value ||
      colors != oldDelegate.colors ||
      depth != oldDelegate.depth;
}

class AnswerChoiceTile extends StatelessWidget {
  const AnswerChoiceTile({
    super.key,
    required this.answer,
    required this.selected,
    required this.onPressed,
    this.compact = false,
  });
  final int answer;
  final bool selected;
  final VoidCallback? onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$answer',
    button: true,
    selected: selected,
    enabled: onPressed != null,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      height: compact ? 70 : 86,
      transform: Matrix4.translationValues(0, selected ? 3 : 0, 0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected ? const Color(0xFF278CD6) : const Color(0xFFBED8E8),
          width: 2,
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: selected
              ? const [Color(0xFFDEFAFF), Color(0xFF95D5FA)]
              : const [Color(0xFFFFFFFF), Color(0xFFE0EFF9)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF8BB3CC),
            offset: Offset(0, selected ? 3 : 6),
          ),
          const BoxShadow(
            color: Color(0x26235372),
            blurRadius: 5,
            offset: Offset(0, 7),
          ),
        ],
      ),
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: Colors.white.withValues(alpha: .9),
            width: 1.5,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: AudioService.tap(onPressed),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 2 : 7),
              child: Center(
                child: ExcludeSemantics(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SculptedMathText(
                      '$answer',
                      height: compact ? 39 : 48,
                      depth: 1,
                      colors: const [
                        Color(0xFF213A66),
                        Color(0xFF182F56),
                        Color(0xFF102343),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class GlossySubmitButton extends StatefulWidget {
  const GlossySubmitButton({
    super.key,
    required this.label,
    required this.onPressed,
  });
  final String label;
  final VoidCallback? onPressed;

  @override
  State<GlossySubmitButton> createState() => _GlossySubmitButtonState();
}

class _GlossySubmitButtonState extends State<GlossySubmitButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: widget.onPressed != null,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 100),
      transform: Matrix4.translationValues(0, _pressed ? 4 : 0, 0),
      constraints: const BoxConstraints(minHeight: 72),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0xFF009A24), width: 2),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF63FF53),
            Color(0xFF09E629),
            Color(0xFF00BF22),
            Color(0xFF009A21),
          ],
          stops: [0, .25, .5, 1],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF007C23),
            offset: Offset(0, _pressed ? 2 : 6),
          ),
          const BoxShadow(
            color: Color(0x33328947),
            blurRadius: 7,
            offset: Offset(0, 7),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: 3,
            left: 14,
            right: 14,
            height: 19,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xCAFFFFFF), Color(0x00FFFFFF)],
                ),
              ),
            ),
          ),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(28),
              onTap: AudioService.tap(widget.onPressed),
              onHighlightChanged: (pressed) =>
                  setState(() => _pressed = pressed),
              child: Container(
                constraints: const BoxConstraints(minHeight: 72),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 18,
                ),
                alignment: Alignment.center,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                      letterSpacing: .6,
                      height: 1.15,
                      shadows: [
                        Shadow(color: Color(0xFF008128), offset: Offset(0, 2)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
