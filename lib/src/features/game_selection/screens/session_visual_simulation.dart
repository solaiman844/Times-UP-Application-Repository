import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shared/widgets/sculpted_math.dart';
import 'session_widgets.dart';

enum MultiplicationModel { array, line, grouping }

extension MultiplicationModelContent on MultiplicationModel {
  String title(LessonLanguage language) => translate(
    language,
    switch (this) {
      MultiplicationModel.array => 'ROW / COLUMN',
      MultiplicationModel.line => 'LINE',
      MultiplicationModel.grouping => 'GROUPING',
    },
    switch (this) {
      MultiplicationModel.array => 'HANAY / KOLUM',
      MultiplicationModel.line => 'LINYA',
      MultiplicationModel.grouping => 'PAGPAPANGKAT',
    },
  );

  String instructions(LessonLanguage language, int first, int second) {
    final total = first * second;
    return translate(
      language,
      switch (this) {
        MultiplicationModel.array =>
          'There are $first rows and $second columns. Count $second in each row: $first × $second = $total.',
        MultiplicationModel.line =>
          'Start at 0. Make $second equal jumps of $first. You land on $total: $second × $first = $total.',
        MultiplicationModel.grouping =>
          'There are $second equal groups with $first objects in each group. Count all the objects: $second × $first = $total.',
      },
      switch (this) {
        MultiplicationModel.array =>
          'May $first na hanay at $second na kolum. Bumilang ng tig-$second sa bawat hanay: $first × $second = $total.',
        MultiplicationModel.line =>
          'Magsimula sa 0. Lumundag nang tig-$first, $second na beses. Darating ka sa $total: $second × $first = $total.',
        MultiplicationModel.grouping =>
          'May $second na pantay na pangkat na may tig-$first na bagay. Bilangin ang lahat: $second × $first = $total.',
      },
    );
  }
}

/// Reference layout using the game's existing raised buttons and math glyphs.
class SessionVisualSimulation extends StatelessWidget {
  const SessionVisualSimulation({
    super.key,
    required this.mode,
    required this.first,
    required this.second,
    required this.selectedFactor,
    required this.language,
    required this.onSelectFactor,
    required this.onAdjust,
    required this.onReset,
    required this.onHint,
    required this.onPrevious,
    required this.onFinish,
  });

  final MultiplicationModel mode;
  final int first, second, selectedFactor;
  final LessonLanguage language;
  final ValueChanged<int> onSelectFactor, onAdjust;
  final VoidCallback onReset, onHint, onPrevious;
  final VoidCallback? onFinish;

  @override
  Widget build(BuildContext context) {
    String t(String en, String fil) => translate(language, en, fil);
    final labels = switch (mode) {
      MultiplicationModel.array => (t('ROWS', 'HANAY'), t('COLUMNS', 'KOLUM')),
      MultiplicationModel.line => (
        t('JUMP SIZE', 'LAKI NG LUNDAG'),
        t('JUMPS', 'MGA LUNDAG'),
      ),
      MultiplicationModel.grouping => (
        t('IN EACH GROUP', 'SA BAWAT PANGKAT'),
        t('GROUPS', 'MGA PANGKAT'),
      ),
    };
    final selected = selectedFactor == 0 ? first : second;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (var index = 0; index < 2; index++) ...[
              if (index == 1) const SizedBox(width: 16),
              Expanded(
                child: _FactorPanel(
                  value: index == 0 ? first : second,
                  label: index == 0 ? labels.$1 : labels.$2,
                  selected: selectedFactor == index,
                  onTap: () => onSelectFactor(index),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: SessionReferenceButton(
                label: t('RESET', 'ULITIN'),
                color: const Color(0xFFFF9633),
                onPressed: onReset,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: SessionReferenceButton(
                label: t('HINT', 'PAHIWATIG'),
                color: const Color(0xFF9B7BFF),
                onPressed: onHint,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        LessonPanel(
          children: [
            MultiplicationModelBoard(mode: mode, first: first, second: second),
            const SizedBox(height: 12),
            Text(
              mode.instructions(language, first, second),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: SessionReferenceButton(
                label: t('INCREASE', 'DAGDAGAN'),
                color: const Color(0xFF39B87C),
                onPressed: selected < 9 ? () => onAdjust(1) : null,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: SessionReferenceButton(
                label: t('DECREASE', 'BAWASAN'),
                color: const Color(0xFF08AFE3),
                onPressed: selected > 1 ? () => onAdjust(-1) : null,
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Text(
            t(
              'Tap a number to change it. Values: 1–9.',
              'Pumili ng bilang na babaguhin. Halaga: 1–9.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
            ),
          ),
        ),
        SessionReferenceButton(
          label: t('PREVIOUS', 'NAUNA'),
          color: const Color(0xFF7658D9),
          onPressed: onPrevious,
        ),
        const SizedBox(height: 22),
        SessionReferenceButton(
          label: t('GO BACK TO SESSION', 'BUMALIK SA SESYON'),
          color: const Color(0xFF39B87C),
          onPressed: onFinish,
        ),
      ],
    );
  }
}

class _FactorPanel extends StatelessWidget {
  const _FactorPanel({
    required this.value,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final int value;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: '$label: $value',
    child: Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: selected
              ? const [Color(0xFFFFDC86), Color(0xFFFFC552), Color(0xFFEDAC38)]
              : const [Color(0xFFBCA0FF), Color(0xFF9B7BFF), Color(0xFF7658D9)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white, width: selected ? 4 : 3),
        boxShadow: [
          BoxShadow(
            color: selected ? const Color(0xFFC78A39) : const Color(0xFF5238AA),
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
            child: Column(
              children: [
                SizedBox(
                  height: 36,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                SculptedMathText(
                  '$value',
                  height: 78,
                  colors: const [
                    Color(0xFF4EE8FF),
                    Color(0xFF009EFA),
                    Color(0xFF0060D9),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Future<MultiplicationModel?> showMultiplicationModelChooser(
  BuildContext context, {
  required LessonLanguage language,
  required MultiplicationModel current,
}) => showDialog<MultiplicationModel>(
  context: context,
  barrierColor: const Color(0xAA244953),
  builder: (dialogContext) => _VisualLessonDialog(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HudHeading(
          title: translate(language, 'CHOOSE SIMULATION', 'PUMILI NG MODELO'),
        ),
        const SizedBox(height: 36),
        for (final mode in MultiplicationModel.values) ...[
          SessionReferenceButton(
            label: mode.title(language),
            color: mode == current
                ? const Color(0xFF39B87C)
                : const Color(0xFF9B7BFF),
            onPressed: () => Navigator.pop(dialogContext, mode),
          ),
          const SizedBox(height: 22),
        ],
        const SizedBox(height: 24),
        SessionReferenceButton(
          label: translate(language, 'BACK', 'BUMALIK'),
          color: const Color(0xFFEE6262),
          onPressed: () => Navigator.pop(dialogContext),
        ),
      ],
    ),
  ),
);

Future<LessonLanguage?> showMultiplicationModelInfo(
  BuildContext context, {
  required LessonLanguage language,
  required MultiplicationModel mode,
  required int first,
  required int second,
}) => showDialog<LessonLanguage>(
  context: context,
  barrierDismissible: false,
  barrierColor: const Color(0xAA244953),
  builder: (_) => _ModelInformation(
    language: language,
    mode: mode,
    first: first,
    second: second,
  ),
);

class _ModelInformation extends StatefulWidget {
  const _ModelInformation({
    required this.language,
    required this.mode,
    required this.first,
    required this.second,
  });
  final LessonLanguage language;
  final MultiplicationModel mode;
  final int first, second;
  @override
  State<_ModelInformation> createState() => _ModelInformationState();
}

class _ModelInformationState extends State<_ModelInformation> {
  late LessonLanguage language = widget.language;
  String t(String en, String fil) => translate(language, en, fil);
  @override
  Widget build(BuildContext context) => _VisualLessonDialog(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              flex: 3,
              child: _HudHeading(title: t('INFORMATION', 'IMPORMASYON')),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SessionReferenceButton(
                label: const ['ENG', 'FIL', 'BOTH'][language.index],
                onPressed: () => setState(
                  () => language =
                      LessonLanguage.values[(language.index + 1) % 3],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        LessonPanel(
          amber: true,
          children: [
            Text(
              widget.mode.title(language),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            MultiplicationModelBoard(
              mode: widget.mode,
              first: widget.first,
              second: widget.second,
            ),
            const SizedBox(height: 16),
            Text(
              widget.mode.instructions(language, widget.first, widget.second),
              style: const TextStyle(fontSize: 18),
            ),
            const Divider(height: 28),
            Text(
              t('HOW TO USE', 'PAANO GAMITIN'),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Text(
              t(
                '1. Tap either number panel to select it.\n2. Use INCREASE or DECREASE to change the selected number.\n3. Count the objects or equal jumps. The model shows the new total.\n4. Use the title button to choose another model. RESET returns the numbers to 2 and 3.\n5. Choose GO BACK TO SESSION to save the simulation and return to your session.',
                '1. Pindutin ang panel ng bilang na babaguhin.\n2. Gamitin ang DAGDAGAN o BAWASAN.\n3. Bilangin ang mga bagay o pantay na lundag upang makuha ang kabuuan.\n4. Pindutin ang pamagat para pumili ng ibang modelo. Ibinabalik ng ULITIN ang mga bilang sa 2 at 3.\n5. Piliin ang BUMALIK SA SESYON upang i-save ang simulation at bumalik sa sesyon.',
              ),
              style: const TextStyle(fontSize: 17, height: 1.5),
            ),
          ],
        ),
        SessionReferenceButton(
          label: t('BACK', 'BUMALIK'),
          color: const Color(0xFFEE6262),
          onPressed: () => Navigator.pop(context, language),
        ),
      ],
    ),
  );
}

class _VisualLessonDialog extends StatelessWidget {
  const _VisualLessonDialog({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 10),
        child: child,
      ),
    ),
  );
}

class _HudHeading extends StatelessWidget {
  const _HudHeading({required this.title});
  final String title;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFA58AFF), Color(0xFF7658D9)],
      ),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Colors.white, width: 3),
      boxShadow: const [
        BoxShadow(color: Color(0xFF5238AA), offset: Offset(0, 6)),
      ],
    ),
    child: Text(
      title,
      textAlign: TextAlign.center,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.w900,
      ),
    ),
  );
}

/// All three representations show exactly first * second objects or units.
class MultiplicationModelBoard extends StatelessWidget {
  const MultiplicationModelBoard({
    super.key,
    required this.mode,
    required this.first,
    required this.second,
    this.visibleRows,
  });
  final MultiplicationModel mode;
  final int first, second;
  final double? visibleRows;
  @override
  Widget build(BuildContext context) => Semantics(
    label: '${mode.name}: $first × $second = ${first * second}',
    child: AspectRatio(
      aspectRatio: 1.6,
      child: CustomPaint(
        painter: _MultiplicationModelPainter(mode, first, second, visibleRows),
      ),
    ),
  );
}

class _MultiplicationModelPainter extends CustomPainter {
  const _MultiplicationModelPainter(
    this.mode,
    this.first,
    this.second,
    this.visibleRows,
  );
  final MultiplicationModel mode;
  final int first, second;
  final double? visibleRows;

  void _bubble(
    Canvas canvas,
    Offset center,
    double radius,
    List<Color> colors,
  ) {
    canvas.drawCircle(
      center + Offset(0, radius * .16),
      radius,
      Paint()..color = Color.lerp(colors.last, Colors.black, .24)!,
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, radius * .045),
    );
  }

  void _text(
    Canvas canvas,
    String value,
    Offset center,
    double fontSize, {
    Color color = const Color(0xFF17354C),
  }) {
    final text = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    const purple = [Color(0xFFD3B5FF), Color(0xFFAD83F0), Color(0xFF7658D9)];
    const blue = [Color(0xFF56E7FF), Color(0xFF08AFE3), Color(0xFF008AC2)];
    final bounds = (Offset.zero & size).deflate(12);
    if (mode == MultiplicationModel.array) {
      if (first <= 0 || second <= 0) return;
      final cell = math.min(bounds.width / second, bounds.height / first);
      for (var row = 0; row < first; row++) {
        final opacity = visibleRows == null
            ? 1.0
            : (visibleRows! - row).clamp(0.0, 1.0);
        if (opacity == 0) continue;
        canvas.saveLayer(
          Offset.zero & size,
          Paint()..color = Colors.white.withValues(alpha: opacity),
        );
        for (var col = 0; col < second; col++) {
          _bubble(
            canvas,
            Offset(
              size.width / 2 + (col - (second - 1) / 2) * cell,
              size.height / 2 + (row - (first - 1) / 2) * cell,
            ),
            cell * .32,
            purple,
          );
        }
        canvas.restore();
      }
    } else if (mode == MultiplicationModel.grouping) {
      final columns = math.min(second, second <= 3 ? second : 3);
      final rows = (second / columns).ceil();
      final cell = math.min(bounds.width / columns, bounds.height / rows);
      final radius = cell * .39;
      for (var group = 0; group < second; group++) {
        final countInRow = math.min(
          columns,
          second - group ~/ columns * columns,
        );
        final center = Offset(
          size.width / 2 + (group % columns - (countInRow - 1) / 2) * cell,
          size.height / 2 + (group ~/ columns - (rows - 1) / 2) * cell,
        );
        _bubble(canvas, center, radius, blue);
        for (var item = 0; item < first; item++) {
          final angle =
              (first == 2 ? 0 : -math.pi / 2) + item * math.pi * 2 / first;
          final dot = first == 1
              ? center
              : center +
                    Offset(math.cos(angle), math.sin(angle)) * radius * .58;
          _bubble(canvas, dot, radius * (first <= 4 ? .22 : .15), purple);
        }
      }
    } else {
      final left = 12.0;
      final step = (size.width - 24) / second;
      final baseline = size.height * .67;
      final rise = math.min(size.height * .48, step * .85);
      final paint = Paint()
        ..color = const Color(0xFF008AC2)
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke;
      canvas.drawLine(
        Offset(left, baseline),
        Offset(size.width - 12, baseline),
        paint,
      );
      for (var jump = 0; jump < second; jump++) {
        final start = left + jump * step;
        final path = Path()
          ..moveTo(start, baseline - 9)
          ..cubicTo(
            start,
            baseline - rise,
            start + step,
            baseline - rise,
            start + step,
            baseline - 9,
          );
        canvas.drawPath(path, paint);
        final end = Offset(start + step, baseline - 9);
        canvas.drawPath(
          Path()
            ..moveTo(end.dx - 4, end.dy - 8)
            ..lineTo(end.dx, end.dy)
            ..lineTo(end.dx + 4, end.dy - 8),
          paint,
        );
        _text(
          canvas,
          '+$first',
          Offset(start + step / 2, baseline - rise * .85),
          math.min(18, step * .4),
        );
      }
      for (var index = 0; index <= second; index++) {
        final x = left + index * step;
        _bubble(canvas, Offset(x, baseline), math.min(10, step * .15), blue);
        _text(
          canvas,
          '${index * first}',
          Offset(x, baseline + 25),
          math.min(18, step * .45),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MultiplicationModelPainter oldDelegate) =>
      mode != oldDelegate.mode ||
      first != oldDelegate.first ||
      second != oldDelegate.second ||
      visibleRows != oldDelegate.visibleRows;
}
