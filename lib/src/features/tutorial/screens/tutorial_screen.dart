import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/asset_paths.dart';
import '../../../core/services/audio_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../shared/widgets/image_number.dart';
import '../../leveled_practice/screens/practice_screen.dart';
import '../models/tutorial_stage.dart';

class TutorialScreen extends StatefulWidget {
  const TutorialScreen({super.key});

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> {
  int _stageIndex = 0;
  int _lastCompletedStage = 0;
  int _attempts = 0;
  int _hintsRequested = 0;
  int _hintLevel = 0;
  int _practiceIndex = 0;
  int? _selectedAnswer;
  final Set<int> _tappedGroups = {};
  bool _answerCorrect = false;
  bool _loaded = false;
  TutorialLanguage _language = TutorialLanguage.english;

  TutorialStage get _stage => TutorialStage.stages[_stageIndex];
  String get _learnerKey => LearningStore.instance.learner;
  String get _prefix => 'tutorial:$_learnerKey:';

  static const _practiceQuestions = <(int, int)>[(2, 3), (3, 4), (5, 2)];

  @override
  void initState() {
    super.initState();
    unawaited(AudioService.playMusic(MusicScene.day));
    _loadProgress();
  }

  @override
  void dispose() {
    unawaited(AudioService.playMusic(MusicScene.menu));
    super.dispose();
  }

  Future<void> _loadProgress() async {
    final preferences = await SharedPreferences.getInstance();
    final completed = preferences.getInt('${_prefix}lastCompletedStage') ?? 0;
    if (!mounted) return;
    setState(() {
      _lastCompletedStage = completed.clamp(0, TutorialStage.totalStageCount);
      _stageIndex = completed >= TutorialStage.totalStageCount
          ? 0
          : completed.clamp(0, TutorialStage.totalStageCount - 1);
      _attempts = preferences.getInt('${_prefix}attempts') ?? 0;
      _hintsRequested = preferences.getInt('${_prefix}hintsRequested') ?? 0;
      _language = preferences.getString('voiceLanguage') == 'fil'
          ? TutorialLanguage.filipino
          : TutorialLanguage.english;
      _loaded = true;
    });
  }

  Future<void> _saveProgress({bool completed = false}) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt(
      '${_prefix}lastCompletedStage',
      _lastCompletedStage,
    );
    await preferences.setInt('${_prefix}attempts', _attempts);
    await preferences.setInt('${_prefix}hintsRequested', _hintsRequested);
    if (completed) {
      await preferences.setBool('${_prefix}completed', true);
      await preferences.setString(
        '${_prefix}completionDate',
        DateTime.now().toIso8601String(),
      );
    }
  }

  bool get _interactionComplete {
    if (_stageIndex < _lastCompletedStage) return true;
    return switch (_stage.interaction) {
      TutorialInteraction.tapEveryGroup || TutorialInteraction.tapEveryRow =>
        _tappedGroups.length == _stage.groups,
      TutorialInteraction.countObjects ||
      TutorialInteraction.chooseNextCount ||
      TutorialInteraction.chooseAnswer => _answerCorrect,
      TutorialInteraction.requestEveryHint => _hintLevel == 3,
      TutorialInteraction.completePractice =>
        _practiceIndex >= _practiceQuestions.length,
      TutorialInteraction.chooseNextStep => true,
    };
  }

  void _resetInteraction() {
    _tappedGroups.clear();
    _selectedAnswer = null;
    _answerCorrect = false;
    _hintLevel = 0;
    _practiceIndex = 0;
  }

  Future<void> _next() async {
    if (!_interactionComplete || _stageIndex >= TutorialStage.stages.length - 1) {
      return;
    }
    _lastCompletedStage = _lastCompletedStage.clamp(
      _stage.number,
      TutorialStage.totalStageCount,
    );
    await _saveProgress();
    if (!mounted) return;
    setState(() {
      _stageIndex++;
      _resetInteraction();
    });
    if (_stage.kind == TutorialStageKind.completion) {
      _lastCompletedStage = TutorialStage.totalStageCount;
      unawaited(AudioService.playVictory());
      await _saveProgress(completed: true);
    }
  }

  void _previous() {
    if (_stageIndex == 0) return;
    setState(() {
      _stageIndex--;
      _resetInteraction();
    });
  }

  Future<void> _exit() async {
    await _saveProgress();
    if (mounted) Navigator.pop(context);
  }

  void _chooseAnswer(int answer, int correctAnswer) {
    setState(() {
      _attempts++;
      _selectedAnswer = answer;
      _answerCorrect = answer == correctAnswer;
    });
    _saveProgress();
  }

  void _showNextHint() {
    if (_hintLevel >= 3) return;
    setState(() {
      _hintLevel++;
      _hintsRequested++;
    });
    _saveProgress();
  }

  void _answerPractice(int answer) {
    if (_practiceIndex >= _practiceQuestions.length) return;
    final question = _practiceQuestions[_practiceIndex];
    final correct = question.$1 * question.$2;
    setState(() {
      _attempts++;
      _selectedAnswer = answer;
      _answerCorrect = answer == correct;
    });
    _saveProgress();
    if (answer != correct) return;
    Future<void>.delayed(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      setState(() {
        _practiceIndex++;
        _selectedAnswer = null;
        _answerCorrect = false;
      });
    });
  }

  void _replay() {
    setState(() {
      _stageIndex = 0;
      _resetInteraction();
    });
  }

  void _startLearning() {
    final hasPretest = LearningStore.instance.assessment('pretest').isNotEmpty;
    if (hasPretest) {
      Navigator.pop(context);
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => const PracticeScreen(mode: 'pretest'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) _exit();
    },
    child: Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/adventure_ingame_ui/day_ingame_bg.jpg',
            fit: BoxFit.cover,
          ),
          Container(color: const Color(0x1AFFFFFF)),
          SafeArea(
            child: !_loaded
                ? const Center(child: CircularProgressIndicator())
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                        child: Column(
                          children: [
                            _buildHeader(),
                            const SizedBox(height: 8),
                            Expanded(
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: const Color(0xF7FFF1C8),
                                  borderRadius: BorderRadius.circular(28),
                                  border: Border.all(
                                    color: const Color(0xFFE29B28),
                                    width: 4,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x554A2A08),
                                      blurRadius: 8,
                                      offset: Offset(3, 5),
                                    ),
                                  ],
                                ),
                                child: _buildStageContent(),
                              ),
                            ),
                            if (_stage.kind != TutorialStageKind.completion) ...[
                              const SizedBox(height: 9),
                              _buildNavigation(),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    ),
  );

  Widget _buildHeader() => Row(
    children: [
      IconButton.filled(
        tooltip: 'Exit tutorial',
        onPressed: AudioService.tap(_exit),
        icon: const Icon(Icons.close),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          children: [
            Text(
              'TUTORIAL ${_stage.number}/${TutorialStage.totalStageCount}',
              style: const TextStyle(
                color: Color(0xFFC80B08),
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 5),
            LinearProgressIndicator(
              value: _stage.number / TutorialStage.totalStageCount,
              minHeight: 9,
              borderRadius: BorderRadius.circular(10),
              color: const Color(0xFF54B94A),
              backgroundColor: const Color(0xFFFFE59B),
            ),
          ],
        ),
      ),
      const SizedBox(width: 8),
      TextButton(
        onPressed: () => setState(() {
          _language = _language == TutorialLanguage.english
              ? TutorialLanguage.filipino
              : TutorialLanguage.english;
        }),
        child: Text(
          _language == TutorialLanguage.english ? 'FIL' : 'EN',
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
    ],
  );

  Widget _buildStageContent() => Column(
    children: [
      Text(
        _stage.title.inLanguage(_language),
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Color(0xFFC80B08),
          fontSize: 25,
          fontWeight: FontWeight.w900,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        _stage.prompt.inLanguage(_language),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 10),
      Expanded(child: _buildActivity()),
      if (_interactionComplete &&
          _stage.kind != TutorialStageKind.completion) ...[
        const SizedBox(height: 8),
        Text(
          _stage.explanation.inLanguage(_language),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFF267B35),
            fontSize: 17,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    ],
  );

  Widget _buildActivity() {
    return switch (_stage.kind) {
      TutorialStageKind.equalGroups || TutorialStageKind.arrays =>
        _buildObjectGroups(tappable: true),
      TutorialStageKind.objectCounting => _buildCountingActivity(),
      TutorialStageKind.skipCounting => _buildSkipCounting(),
      TutorialStageKind.cartoonNumbers => _buildNumberQuestion(),
      TutorialStageKind.learningHints => _buildHints(),
      TutorialStageKind.mixedPractice => _buildPractice(),
      TutorialStageKind.completion => _buildCompletion(),
    };
  }

  Widget _buildObjectGroups({required bool tappable}) => Center(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: List.generate(_stage.groups, (groupIndex) {
              final selected = _tappedGroups.contains(groupIndex);
              return Semantics(
                button: tappable,
                label: 'Group ${groupIndex + 1}',
                child: InkWell(
                  onTap: !tappable
                      ? null
                      : () => setState(() => _tappedGroups.add(groupIndex)),
                  borderRadius: BorderRadius.circular(18),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0x885ACB58)
                          : const Color(0x88FFFFFF),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: selected
                            ? const Color(0xFF388E3C)
                            : const Color(0xFFE4A126),
                        width: 3,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(
                        _stage.objectsPerGroup,
                        (_) => Image.asset(
                          AssetPaths.fruits[0],
                          width: 34,
                          height: 34,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 16),
          if (_interactionComplete) ...[
            Text(
              _stage.repeatedAdditionSentence,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            ImageNumber(_stage.multiplicationSentence, height: 55),
          ],
        ],
      ),
    ),
  );

  Widget _buildCountingActivity() => Column(
    children: [
      Expanded(child: _buildObjectGroups(tappable: false)),
      _buildAnswerChoices(_stage.answerChoices, _stage.answer),
    ],
  );

  Widget _buildSkipCounting() => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        children: [
          for (final value in _stage.skipCounts.take(_stage.groups - 1))
            ImageNumber('$value', height: 48),
          const Text('?', style: TextStyle(fontSize: 42, fontWeight: FontWeight.w900)),
        ],
      ),
      const SizedBox(height: 24),
      _buildAnswerChoices(_stage.answerChoices, _stage.answer),
    ],
  );

  Widget _buildNumberQuestion() => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      ImageNumber('${_stage.groups} × ${_stage.objectsPerGroup}', height: 72),
      const SizedBox(height: 26),
      _buildAnswerChoices(_stage.answerChoices, _stage.answer),
    ],
  );

  Widget _buildAnswerChoices(List<int> choices, int correctAnswer) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 10,
    runSpacing: 10,
    children: [
      for (final answer in choices)
        Semantics(
          button: true,
          label: 'Answer $answer',
          child: InkWell(
            onTap: () => _chooseAnswer(answer, correctAnswer),
            child: Container(
              width: 92,
              height: 74,
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: _selectedAnswer == answer
                    ? (_answerCorrect
                          ? const Color(0xFFB8EB9E)
                          : const Color(0xFFFFB4A8))
                    : const Color(0xFFFFE693),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFD69725), width: 3),
              ),
              child: ImageNumber('$answer', height: 54),
            ),
          ),
        ),
    ],
  );

  Widget _buildHints() => Column(
    children: [
      Expanded(
        child: ListView.separated(
          padding: EdgeInsets.zero,
          itemCount: _hintLevel,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) => Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFE59B),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE4A126), width: 2),
            ),
            child: Text(
              '${index + 1}. ${_stage.hints[index].inLanguage(_language)}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
      FilledButton.icon(
        onPressed: _hintLevel == 3 ? null : AudioService.tap(_showNextHint),
        icon: const Icon(Icons.lightbulb),
        label: Text(_hintLevel == 0 ? 'SHOW HINT' : 'NEXT HINT'),
      ),
    ],
  );

  Widget _buildPractice() {
    if (_practiceIndex >= _practiceQuestions.length) {
      return const Center(
        child: Icon(Icons.emoji_events, color: Colors.amber, size: 110),
      );
    }
    final question = _practiceQuestions[_practiceIndex];
    final answer = question.$1 * question.$2;
    final choices = [answer - 2, answer, answer + 2];
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          '${_practiceIndex + 1}/${_practiceQuestions.length}',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        ImageNumber('${question.$1} × ${question.$2}', height: 70),
        const SizedBox(height: 22),
        Wrap(
          spacing: 10,
          children: [
            for (final choice in choices)
              FilledButton(
                onPressed: () => _answerPractice(choice),
                child: ImageNumber('$choice', height: 44),
              ),
          ],
        ),
        if (_selectedAnswer != null && !_answerCorrect) ...[
          const SizedBox(height: 14),
          const Text(
            'Good try! Count the groups and try again.',
            style: TextStyle(color: Color(0xFFC80B08), fontWeight: FontWeight.w800),
          ),
        ],
      ],
    );
  }

  Widget _buildCompletion() => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Image.asset('assets/images/game_star/star.png', width: 110, height: 110),
      const SizedBox(height: 16),
      Text(
        _stage.prompt.inLanguage(_language),
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Color(0xFF267B35),
          fontSize: 24,
          fontWeight: FontWeight.w900,
        ),
      ),
      const SizedBox(height: 24),
      SizedBox(
        width: 240,
        child: FilledButton(
          onPressed: AudioService.tap(_startLearning),
          child: const Text('START LEARNING'),
        ),
      ),
      const SizedBox(height: 10),
      SizedBox(
        width: 240,
        child: OutlinedButton(
          onPressed: AudioService.tap(_replay),
          child: const Text('REPLAY TUTORIAL'),
        ),
      ),
    ],
  );

  Widget _buildNavigation() => Row(
    children: [
      Expanded(
        child: OutlinedButton.icon(
          onPressed: _stageIndex == 0 ? null : AudioService.tap(_previous),
          icon: const Icon(Icons.arrow_back),
          label: const Text('PREVIOUS'),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: FilledButton.icon(
          onPressed: _interactionComplete ? AudioService.tap(_next) : null,
          iconAlignment: IconAlignment.end,
          icon: const Icon(Icons.arrow_forward),
          label: const Text('NEXT'),
        ),
      ),
    ],
  );
}
