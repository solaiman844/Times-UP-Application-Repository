import 'package:flutter/material.dart';

import '../../../shared/widgets/sculpted_math.dart';
import '../models/hint_solution.dart';
import 'session_visual_simulation.dart';

class SessionHintScene extends StatelessWidget {
  const SessionHintScene({
    super.key,
    required this.step,
    required this.animation,
    required this.representation,
  });
  final HintStep step;
  final Animation<double> animation;
  final String representation;

  @override
  Widget build(BuildContext context) {
    final tokens = RegExp(
      r'\d+|[?×+÷=−≈_]',
    ).allMatches(step.equation).map((match) => match[0]!).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (tokens.isNotEmpty)
          Semantics(
            label: step.equation,
            excludeSemantics: true,
            child: Container(
              key: ValueKey('hint-equation-${step.equation}'),
              constraints: const BoxConstraints(minHeight: 100),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFF0FCFF), Color(0xFFE2EEFF)],
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFD4E2F1), width: 2),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: AnimatedBuilder(
                  animation: animation,
                  builder: (_, _) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var index = 0; index < tokens.length; index++)
                        _token(tokens[index], index, tokens.length),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (step.working != null) ...[
          const SizedBox(height: 18),
          Semantics(
            label: step.working,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SculptedMathText(
                  step.working!,
                  height: 48,
                  colors: const [
                    Color(0xFFB0F898),
                    Color(0xFF39B87C),
                    Color(0xFF138453),
                  ],
                ),
              ),
            ),
          ),
        ],
        if (step.latticeA != null && step.latticeB != null) ...[
          const SizedBox(height: 18),
          _HintLattice(step: step),
        ],
        if (step.arrayRows != null && step.arrayColumns != null) ...[
          const SizedBox(height: 12),
          if (step.arrayColumns == 0)
            const Text(
              '0',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
            )
          else
            SizedBox(
              height: 115,
              child: AnimatedBuilder(
                animation: animation,
                builder: (_, _) => MultiplicationModelBoard(
                  key: const ValueKey('hint-row-column-array'),
                  mode: MultiplicationModel.array,
                  first: step.arrayRows!,
                  second: step.arrayColumns!,
                  visibleRows: step.arrayRows! * animation.value,
                ),
              ),
            ),
        ],
        if (step.groups != null) ...[
          const SizedBox(height: 18),
          if (representation == 'line')
            Row(
              children: [
                for (var index = 0; index <= step.totalGroups!; index++)
                  Expanded(
                    child: Column(
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: index <= step.groups!
                                ? const Color(0xFF08AFE3)
                                : const Color(0xFFD4E2F1),
                          ),
                        ),
                        const SizedBox(height: 6),
                        FittedBox(
                          child: Text(
                            '${index * step.groupSize!}',
                            style: const TextStyle(
                              fontSize: 14,
                              color: Color(0xFF17354C),
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            )
          else
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var group = 1; group <= step.totalGroups!; group++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: group <= step.groups!
                          ? const Color(0xFF9B7BFF)
                          : const Color(0xFFEDF0F5),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Text(
                      '${group * step.groupSize!}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: group <= step.groups!
                            ? Colors.white
                            : const Color(0xFF7F8A9A),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ],
    );
  }

  Widget _token(String value, int index, int count) {
    final start = index / (count + 3);
    final end = (index + 3) / (count + 3);
    final progress = Curves.easeOutBack.transform(
      ((animation.value - start) / (end - start)).clamp(0.0, 1.0),
    );
    final numeric = RegExp(r'^\d+$').hasMatch(value);
    final colors = index == count - 1
        ? const [Color(0xFFB0F898), Color(0xFF39B87C), Color(0xFF138453)]
        : index == 0
        ? const [Color(0xFF4EE8FF), Color(0xFF009EFA), Color(0xFF0060D9)]
        : const [Color(0xFFFFCF68), Color(0xFFFF892E), Color(0xFFE45E00)];
    return Opacity(
      opacity: progress.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(
          (1 - progress) * (numeric ? 15 : 0),
          (1 - progress) * -20,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: numeric || value == '?' || value == '×' || value == '='
              ? SculptedMathText(value, height: 48, colors: colors)
              : Text(
                  value,
                  style: const TextStyle(
                    fontSize: 47,
                    color: Color(0xFF526781),
                    fontWeight: FontWeight.w900,
                  ),
                ),
        ),
      ),
    );
  }
}

class _HintLattice extends StatelessWidget {
  const _HintLattice({required this.step});
  final HintStep step;

  @override
  Widget build(BuildContext context) {
    final top = '${step.latticeA}'.split('').map(int.parse).toList();
    final side = '${step.latticeB}'.split('').map(int.parse).toList();
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 270),
        child: Column(
          children: [
            Row(
              children: [
                for (final digit in top)
                  Expanded(
                    child: Center(child: Text('$digit', style: _label)),
                  ),
                const SizedBox(width: 24),
              ],
            ),
            for (var row = 0; row < side.length; row++)
              Row(
                children: [
                  for (var col = 0; col < top.length; col++)
                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: CustomPaint(
                          painter: _HintDiagonal(),
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0x55FFC552),
                              border: Border.all(
                                color: const Color(0xFFB48525),
                              ),
                            ),
                            child: Stack(
                              children: [
                                if (row * top.length + col <
                                    (step.revealedBoxes ?? 0)) ...[
                                  Align(
                                    alignment: const Alignment(-.65, -.65),
                                    child: Text(
                                      '${top[col] * side[row] ~/ 10}',
                                      style: _label,
                                    ),
                                  ),
                                  Align(
                                    alignment: const Alignment(.65, .65),
                                    child: Text(
                                      '${top[col] * side[row] % 10}',
                                      style: _label,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  SizedBox(
                    width: 24,
                    child: Center(child: Text('${side[row]}', style: _label)),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  static const _label = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w800,
    color: Color(0xFF17354C),
  );
}

class _HintDiagonal extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) => canvas.drawLine(
    Offset(0, size.height),
    Offset(size.width, 0),
    Paint()
      ..color = const Color(0xFFB48525)
      ..strokeWidth = 1.5,
  );

  @override
  bool shouldRepaint(_HintDiagonal oldDelegate) => false;
}
