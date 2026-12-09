import 'package:flutter/material.dart';
import '../../../core/math_engine/step_solver.dart';
import '../../../shared/models/question.dart';
import '../../../shared/widgets/game_card.dart';

class AreaModelScreen extends StatelessWidget {
  const AreaModelScreen({
    super.key,
    this.question = const Question(47, 23, level: 3),
  });
  final Question question;
  @override
  Widget build(BuildContext context) {
    final columns = placeParts(question.a);
    final rows = placeParts(question.b);
    return LearningPage(
      title: 'Area / box model',
      children: [
        Text(
          question.label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Text(
          '${question.a} = ${columns.join(' + ')}\n${question.b} = ${rows.join(' + ')}',
          style: const TextStyle(fontSize: 24),
        ),
        const SizedBox(height: 16),
        const Text(
          'Split the sides by place value. Multiply inside each box. (Boxes are not to scale.)',
        ),
        const SizedBox(height: 12),
        Table(
          border: TableBorder.all(color: Colors.white, width: 3),
          children: [
            TableRow(
              children: [
                const SizedBox(),
                for (final col in columns)
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      '$col',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 22),
                    ),
                  ),
              ],
            ),
            for (int r = 0; r < rows.length; r++)
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      '${rows[r]}',
                      style: const TextStyle(fontSize: 22),
                    ),
                  ),
                  for (int c = 0; c < columns.length; c++)
                    Container(
                      color: (r + c).isEven
                          ? Colors.blue.shade100
                          : Colors.amber.shade100,
                      padding: const EdgeInsets.symmetric(
                        vertical: 24,
                        horizontal: 4,
                      ),
                      child: Text(
                        '${columns[c]} × ${rows[r]}\n${columns[c] * rows[r]}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          '${[for (final r in rows)
            for (final c in columns) r * c].join(' + ')}\n= ${question.answer}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
        ),
        const Text(
          'Each box is one partial product. Add all the boxes to find the whole area.',
          style: TextStyle(fontSize: 20),
        ),
      ],
    );
  }
}
