import '../../../core/services/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/math_engine/step_solver.dart';
import '../../../shared/models/question.dart';
import '../../../shared/widgets/game_card.dart';
import 'area_model_screen.dart';

class StepByStepScreen extends StatefulWidget {
  const StepByStepScreen({super.key});
  @override
  State<StepByStepScreen> createState() => _StepByStepScreenState();
}

class _StepByStepScreenState extends State<StepByStepScreen> {
  final first = TextEditingController(text: '47');
  final second = TextEditingController(text: '23');
  Question question = const Question(47, 23, level: 3);
  int step = 0;
  String? error;
  @override
  void dispose() {
    first.dispose();
    second.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final steps = solveSteps(question);
    const colors = [
      Colors.blue,
      Colors.deepOrange,
      Colors.purple,
      Colors.teal,
      Colors.brown,
      Colors.indigo,
    ];
    Widget digits(int value) => Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        for (int i = 0; i < value.toString().length; i++)
          SizedBox(
            width: 32,
            child: Text(
              value.toString()[i],
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.bold,
                color:
                    colors[(value.toString().length - i - 1) % colors.length],
              ),
            ),
          ),
      ],
    );
    return LearningPage(
      title: 'Solve it together',
      children: [
        const Text('Try 1–9999 × 1–99, with a product up to 1,000,000.'),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: first,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                decoration: const InputDecoration(labelText: 'First number'),
              ),
            ),
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('×', style: TextStyle(fontSize: 26)),
            ),
            Expanded(
              child: TextField(
                controller: second,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(2),
                ],
                decoration: const InputDecoration(labelText: 'Second number'),
              ),
            ),
          ],
        ),
        if (error != null)
          Text(error!, style: const TextStyle(color: Colors.red)),
        FilledButton(
          onPressed: AudioService.tap(() {
            final a = int.tryParse(first.text) ?? 0;
            final b = int.tryParse(second.text) ?? 0;
            setState(() {
              if (a < 1 || a > 9999 || b < 1 || b > 99 || a * b > 1000000) {
                error = 'Choose numbers within the range above.';
              } else {
                question = Question(a, b);
                step = 0;
                error = null;
              }
            });
          }),
          child: const Text('Show my steps'),
        ),
        const SizedBox(height: 12),
        const Wrap(
          spacing: 10,
          children: [
            Text(
              'Ones',
              style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold),
            ),
            Text(
              'Tens',
              style: TextStyle(
                color: Colors.deepOrange,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'Hundreds',
              style: TextStyle(
                color: Colors.purple,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'Thousands',
              style: TextStyle(color: Colors.teal, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                digits(question.a),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    const Text('×', style: TextStyle(fontSize: 30)),
                    digits(question.b),
                  ],
                ),
                const Divider(),
                digits(question.a * (question.b % 10)),
                if (question.b >= 10) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      const Text('+ ', style: TextStyle(fontSize: 28)),
                      digits(question.a * (question.b ~/ 10)),
                      Container(
                        width: 32,
                        color: Colors.amber.shade200,
                        child: const Text(
                          '0',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Text('Yellow 0 holds the ones place in the tens row.'),
                  const Divider(),
                  digits(question.answer),
                ],
              ],
            ),
          ),
        ),
        Text(
          'Step ${step + 1} of ${steps.length}',
          style: const TextStyle(fontSize: 18),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: Card(
            key: ValueKey('${question.fact}-$step'),
            color: Colors.amber.shade100,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(steps[step], style: const TextStyle(fontSize: 23)),
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: AudioService.tap(
                  step == 0 ? null : () => setState(() => step--),
                ),
                child: const Text('Back'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: AudioService.tap(
                  step == steps.length - 1
                      ? null
                      : () => setState(() => step++),
                ),
                child: const Text('Next step'),
              ),
            ),
          ],
        ),
        TextButton.icon(
          onPressed: AudioService.tap(
            () => openActivity(context, AreaModelScreen(question: question)),
          ),
          icon: const Icon(Icons.grid_on),
          label: const Text('See why: box model'),
        ),
      ],
    );
  }
}
