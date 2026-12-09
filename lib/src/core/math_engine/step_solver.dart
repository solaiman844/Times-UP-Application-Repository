import '../../shared/models/question.dart';

List<String> solveSteps(Question q) {
  final steps = <String>[];
  final digits = q.a.toString().split('').reversed.map(int.parse).toList();
  final multiplier = q.b.toString().split('').reversed.map(int.parse).toList();
  const places = ['ones', 'tens', 'hundreds', 'thousands', 'ten-thousands'];
  int shift = 1;
  final partials = <int>[];
  for (int row = 0; row < multiplier.length; row++) {
    final d = multiplier[row];
    steps.add('Multiply by $d ${places[row]}.');
    int carry = 0;
    for (int col = 0; col < digits.length; col++) {
      final total = digits[col] * d + carry;
      steps.add(
        '${places[col]}: ${digits[col]} × $d${carry > 0 ? ' + $carry carried' : ''} = $total. '
        'Write ${total % 10}${total >= 10 ? '; carry ${total ~/ 10} to ${places[col + 1]}' : ''}.',
      );
      carry = total ~/ 10;
    }
    if (carry > 0) steps.add('Write the remaining carry $carry on the left.');
    final partial = q.a * d * shift;
    partials.add(partial);
    if (row > 0) {
      steps.add('Use a placeholder zero: ${q.a * d} × $shift = $partial.');
    }
    steps.add('Partial product: $partial.');
    shift *= 10;
  }
  steps.add('${partials.join(' + ')} = ${q.answer}');
  return steps;
}

List<int> placeParts(int value) {
  final parts = <int>[];
  int place = 1;
  while (value > 0) {
    if (value % 10 > 0) parts.insert(0, (value % 10) * place);
    value ~/= 10;
    place *= 10;
  }
  return parts;
}

String factHint(Question q) {
  if (q.a <= 12 && q.b <= 12) {
    return '${q.a} groups of ${q.b}:\n${List.generate(q.a, (i) => (i + 1) * q.b).join(', ')}\n'
        '${q.a} × ${q.b} = ${q.answer}. '
        '${q.b == 9 ? 'Nine times a number is ten times it, minus the number.' : 'Split into smaller groups, then add.'}';
  }
  final parts = placeParts(q.b);
  return '${parts.map((p) => '${q.a} × $p = ${q.a * p}').join('\n')}\n'
      'Add: ${parts.map((p) => q.a * p).join(' + ')} = ${q.answer}';
}
