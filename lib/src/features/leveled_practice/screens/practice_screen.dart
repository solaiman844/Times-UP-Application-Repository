import '../../../core/services/audio_service.dart';
import '../../../shared/widgets/image_number.dart';
import '../../../core/constants/asset_paths.dart';
import '../../../shared/widgets/fruit_image.dart';
import '../../../shared/widgets/object_group.dart';
import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../../core/math_engine/question_generator.dart';
import '../../../core/math_engine/step_solver.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/services/voice_prompt_service.dart';
import '../../../shared/models/question.dart';
import '../../../shared/models/student_progress.dart';
import '../../../shared/widgets/custom_number_pad.dart';
import '../../../shared/widgets/game_card.dart';

class PracticeScreen extends StatefulWidget {
  const PracticeScreen({
    super.key,
    this.mode = 'practice',
    this.level = 1,
    this.regrouping,
    this.table,
    this.reviewQuestions = const [],
  });
  final String mode;
  final int level;
  final bool? regrouping;
  final int? table;
  final List<Question> reviewQuestions;
  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen>
    with WidgetsBindingObserver {
  final store = LearningStore.instance;
  final generator = QuestionGenerator();
  final watch = Stopwatch();
  late final String session = DateTime.now().microsecondsSinceEpoch.toString();
  late final List<Question> assessment = generator.assessment();
  late Question question;
  Timer? timer;
  String input = '';
  bool feedback = false;
  bool correct = false;
  bool hinted = false;
  bool saving = false;
  bool finished = false;
  bool foreground = true;
  bool resting = false;
  int remaining = 120;
  int questionSeconds = 0;
  int answered = 0;
  int score = 0;
  String? saveError;
  List<int> choices = [];
  bool get isTest => widget.mode == 'pretest' || widget.mode == 'posttest';
  bool get falling => widget.mode == 'falling';
  String get title => switch (widget.mode) {
    'pretest' => 'Starting check',
    'posttest' => 'Progress check',
    'trainer' => 'Times table trainer',
    'weak' => 'Grow your tricky facts',
    'review' => 'Review your mistakes',
    'falling' => 'Falling numbers',
    'clock' => 'Beat the clock',
    _ => 'Level ${widget.level} practice',
  };

  @override
  void initState() {
    super.initState();
    unawaited(AudioService.playMusic(MusicScene.general));
    WidgetsBinding.instance.addObserver(this);
    nextQuestion();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || finished || !foreground || resting || saving) return;
      setState(() {
        remaining--;
        if (!feedback) questionSeconds++;
      });
      if (remaining <= 0) {
        if (isTest) {
          setState(() => resting = true);
          watch.stop();
        } else {
          finish();
        }
      } else if (falling && !feedback && questionSeconds >= 12) {
        submit(null);
      }
    });
  }

  void nextQuestion() {
    if (isTest) {
      question = assessment[answered];
    } else if (widget.mode == 'review' && widget.reviewQuestions.isNotEmpty) {
      question =
          widget.reviewQuestions[answered % widget.reviewQuestions.length];
    } else if (widget.mode == 'weak' && store.weakFacts.isNotEmpty) {
      final facts = store.weakFacts.take(5).toList();
      question = facts[answered % facts.length];
    } else {
      question = generator.next(
        level: widget.level,
        regrouping: widget.regrouping,
        table: widget.table,
      );
    }
    input = '';
    hinted = false;
    feedback = false;
    questionSeconds = 0;
    final answers = <int>{question.answer};
    while (answers.length < 3) {
      answers.add(max(1, question.answer + generator.random.nextInt(25) - 12));
    }
    choices = answers.toList()..shuffle(generator.random);
    watch
      ..reset()
      ..start();
    VoicePromptService.speak(
      '${question.a} times ${question.b}',
      '${question.a} na beses ng ${question.b}',
    );
  }

  Future<void> submit(int? answer) async {
    if (saving || feedback || finished) return;
    watch.stop();
    setState(() {
      saving = true;
      correct = answer == question.answer;
    });
    try {
      await store.record(
        Attempt(
          question: question,
          given: answer,
          seconds: watch.elapsedMilliseconds / 1000,
          mode: widget.mode,
          session: session,
          date: DateTime.now(),
          hinted: hinted,
        ),
      );
    } catch (_) {
      saveError = 'Progress could not be saved. Please free some device space.';
    }
    if (!mounted) return;
    setState(() {
      answered++;
      if (correct) score++;
      saving = false;
      feedback = true;
    });
    if (!isTest) {
      VoicePromptService.speak(
        correct ? 'Well done!' : 'Let us learn this together.',
        correct ? 'Magaling!' : 'Sabay nating aralin ito.',
      );
    }
  }

  Future<void> finish() async {
    if (finished) return;
    setState(() => finished = true);
    watch.stop();
    timer?.cancel();
    await VoicePromptService.stop();
    unawaited(AudioService.playVictory());
    if (!isTest || answered == assessment.length) {
      try {
        await store.complete(session);
      } catch (_) {
        if (mounted) setState(() => saveError = 'Could not save this session.');
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    if (foreground && !feedback && !finished && !resting) {
      watch.start();
    } else {
      watch.stop();
      VoicePromptService.stop();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    watch.stop();
    VoicePromptService.stop();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(AudioService.playMusic(MusicScene.menu));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (finished) {
      return LearningPage(
        title: 'Good work!',
        children: [
          const Icon(Icons.auto_awesome, size: 90, color: Colors.amber),
          Text(
            '$score of $answered correct',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 16),
          if (isTest)
            Text(
              'Suggested starting level: ${store.startingLevel}. '
              'Practice both sets to earn each level.',
            ),
          const Text(
            'Time for a short rest. Stretch, look away from the screen, and drink some water.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 20),
          ),
          if (saveError != null) Text(saveError!),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: AudioService.tap(() => Navigator.pop(context)),
            child: const Text('Back to activities'),
          ),
        ],
      );
    }
    if (resting) {
      return LearningPage(
        title: 'A little stretch!',
        children: [
          const Icon(Icons.self_improvement, size: 90, color: Colors.green),
          const Text(
            'Rest your eyes and stretch. Your check will wait for you.',
            style: TextStyle(fontSize: 24),
          ),
          FilledButton(
            onPressed: AudioService.tap(() {
              setState(() {
                resting = false;
                remaining = 120;
              });
              if (!feedback) watch.start();
            }),
            child: const Text('I am ready'),
          ),
        ],
      );
    }
    return LearningPage(
      title: title,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isTest
                  ? '${min(answered + 1, assessment.length)} / ${assessment.length}'
                  : '⭐ $score',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            Text(
              isTest
                  ? 'Take your time'
                  : '${remaining ~/ 60}:${(remaining % 60).toString().padLeft(2, '0')}',
              style: const TextStyle(fontSize: 20),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LinearProgressIndicator(
          value: isTest ? answered / assessment.length : remaining / 120,
          minHeight: 8,
        ),
        const SizedBox(height: 16),
        if (falling && !feedback) ...[
          const Text('Tap the answer before the fruit lands!'),
          SizedBox(
            height: 150,
            child: Stack(
              children: [
                AnimatedPositioned(
                  duration: const Duration(seconds: 1),
                  top: questionSeconds / 12 * 100,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Chip(
                      avatar: FruitImage(
                        asset: AssetPaths
                            .fruits[question.a % AssetPaths.fruits.length],
                        size: 32,
                      ),
                      label: ImageNumber(question.label, height: 38),
                    ),
                  ),
                ),
                const Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Divider(thickness: 4, color: Colors.green),
                ),
              ],
            ),
          ),
        ] else
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: ImageNumber(
              question.label,
              key: ValueKey('$answered-${question.fact}'),
              height: 64,
            ),
          ),
        const SizedBox(height: 12),
        if (feedback) ...[
          AnimatedScale(
            scale: correct || isTest ? 1 : .95,
            duration: const Duration(milliseconds: 300),
            child: Icon(
              isTest
                  ? Icons.check_circle_outline
                  : correct
                  ? Icons.stars
                  : Icons.lightbulb,
              size: 70,
              color: isTest
                  ? Colors.blue
                  : correct
                  ? Colors.green
                  : Colors.orange,
            ),
          ),
          Text(
            isTest
                ? 'Answer saved.'
                : correct
                ? 'You did it!'
                : 'Let’s learn this one!',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26),
          ),
          if (!isTest && (!correct || hinted))
            Text(factHint(question), style: const TextStyle(fontSize: 20)),
          if (saveError != null) Text(saveError!),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: AudioService.tap(() {
              if (isTest && answered >= assessment.length) {
                finish();
              } else {
                setState(nextQuestion);
              }
            }),
            child: Text(
              isTest && answered >= assessment.length ? 'See results' : 'Next',
            ),
          ),
        ] else if (falling) ...[
          for (final answer in choices)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FilledButton(
                onPressed: AudioService.tap(
                  saving ? null : () => submit(answer),
                ),
                child: ImageNumber('$answer', height: 40),
              ),
            ),
        ] else ...[
          Container(
            padding: const EdgeInsets.all(12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: ImageNumber(input.isEmpty ? '?' : input, height: 48),
          ),
          CustomNumberPad(
            enabled: !saving,
            onKey: (key) => setState(() {
              if (key == 'Clear') {
                input = '';
              } else if (key == '⌫') {
                if (input.isNotEmpty) {
                  input = input.substring(0, input.length - 1);
                }
              } else if (input.length < 7) {
                input += key;
              }
            }),
          ),
          FilledButton(
            onPressed: AudioService.tap(
              saving || input.isEmpty
                  ? null
                  : () => submit(int.tryParse(input)),
            ),
            child: const Text('Check answer'),
          ),
          if (isTest)
            TextButton(
              onPressed: AudioService.tap(saving ? null : () => submit(null)),
              child: const Text('I do not know yet'),
            ),
          if (!isTest)
            TextButton.icon(
              onPressed: AudioService.tap(() => setState(() => hinted = true)),
              icon: const Icon(Icons.lightbulb_outline),
              label: const Text('Show a hint'),
            ),
          if (hinted) ...[
            Text(factHint(question), style: const TextStyle(fontSize: 18)),
            if (question.level == 1)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: ObjectGroup(
                  rows: question.a,
                  columns: question.b,
                  fruitAsset: AssetPaths
                      .fruits[(question.a - 1) % AssetPaths.fruits.length],
                ),
              ),
          ],
        ],
      ],
    );
  }
}
