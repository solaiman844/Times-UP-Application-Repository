class Question {
  const Question(this.a, this.b, {this.level = 1});
  final int a;
  final int b;
  final int level;
  int get answer => a * b;
  String get fact => '$a x $b';
  String get label => '$a × $b';
}
