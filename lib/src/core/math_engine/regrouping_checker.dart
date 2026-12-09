import '../../shared/models/question.dart';

bool needsRegrouping(Question q) {
  final rows = <int>[];
  int multiplier = q.b;
  int place = 1;
  while (multiplier > 0) {
    final digit = multiplier % 10;
    int number = q.a;
    int carry = 0;
    while (number > 0) {
      final product = (number % 10) * digit + carry;
      if (product >= 10) return true;
      carry = product ~/ 10;
      number ~/= 10;
    }
    rows.add(q.a * digit * place);
    multiplier ~/= 10;
    place *= 10;
  }
  for (int p = 1; p <= q.answer; p *= 10) {
    if (rows.fold<int>(0, (sum, row) => sum + (row ~/ p) % 10) >= 10) {
      return true;
    }
  }
  return false;
}
