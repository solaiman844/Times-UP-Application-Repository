import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/asset_paths.dart';
import '../../../core/math_engine/question_generator.dart';
import '../../../core/services/audio_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../shared/models/question.dart';
import '../../../shared/models/student_progress.dart';
import '../../../shared/widgets/image_number.dart';

class BeatTheClockScreen extends StatefulWidget {
  const BeatTheClockScreen({super.key, this.onMusicChanged});

  final ValueChanged<bool>? onMusicChanged;

  @override
  State<BeatTheClockScreen> createState() => _BeatTheClockScreenState();
}

class _BeatTheClockScreenState extends State<BeatTheClockScreen>
    with WidgetsBindingObserver {
  static const _roundLength = 120;
  final _generator = QuestionGenerator();
  final _store = LearningStore.instance;
  final _questionWatch = Stopwatch();
  String _session = DateTime.now().microsecondsSinceEpoch.toString();
  late Question _question;
  late String _hintFruitAsset;
  Timer? _timer;
  int _remaining = _roundLength;
  int _score = 0;
  int _lives = 3;
  int _answered = 0;
  String _input = '';
  String? _feedback;
  bool _hinted = false;
  bool _paused = false;
  bool _hintVisible = false;
  bool _checking = false;
  bool _finished = false;
  bool _foreground = true;
  bool _musicEnabled = true;
  bool _sessionSaved = false;

  bool get _clockRunning =>
      _foreground && !_paused && !_hintVisible && !_checking && !_finished;

  @override
  void initState() {
    super.initState();
    unawaited(AudioService.playMusic(MusicScene.day));
    WidgetsBinding.instance.addObserver(this);
    _question = _generator.next();
    _hintFruitAsset = _randomFruit();
    _questionWatch.start();
    _loadMusicSetting();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_clockRunning) return;
      if (_remaining <= 1) {
        setState(() => _remaining = 0);
        _finishRound();
      } else {
        setState(() => _remaining--);
      }
    });
  }

  Future<void> _loadMusicSetting() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _musicEnabled = prefs.getBool('backgroundMusicEnabled') ?? true;
      });
    }
  }

  void _syncWatch() {
    if (_clockRunning) {
      _questionWatch.start();
    } else {
      _questionWatch.stop();
    }
  }

  void _enterDigit(int digit) {
    if (_checking || _finished || _paused || _hintVisible) return;
    unawaited(AudioService.playClick());
    final requiredDigits = _question.answer.toString().length;
    if (_input.length >= requiredDigits) return;
    setState(() => _input += '$digit');
    if (_input.length == requiredDigits) {
      _checkAnswer(int.parse(_input));
    }
  }

  Future<void> _checkAnswer(int answer) async {
    if (_checking || _finished) return;
    _questionWatch.stop();
    final currentQuestion = _question;
    final correct = answer == currentQuestion.answer;
    final elapsed = _questionWatch.elapsedMilliseconds / 1000;
    setState(() {
      _checking = true;
      _answered++;
      if (correct) {
        _score++;
        _feedback = 'GREAT!';
      } else {
        _lives--;
        _feedback = '${currentQuestion.answer}';
      }
    });

    try {
      await _store.record(
        Attempt(
          question: currentQuestion,
          given: answer,
          seconds: elapsed,
          mode: 'clock',
          session: _session,
          date: DateTime.now(),
          hinted: _hinted,
        ),
      );
    } catch (_) {
      // A failed local save should never interrupt a timed round.
    }

    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted || _finished) return;
    if (_lives <= 0 || _remaining <= 0) {
      await _finishRound();
      return;
    }
    setState(() {
      _question = _generator.next();
      _hintFruitAsset = _randomFruit(previous: _hintFruitAsset);
      _input = '';
      _feedback = null;
      _hinted = false;
      _checking = false;
      _questionWatch
        ..reset()
        ..start();
    });
  }

  Future<void> _saveSession() async {
    if (_sessionSaved || _answered == 0) return;
    _sessionSaved = true;
    try {
      await _store.complete(_session);
    } catch (_) {
      _sessionSaved = false;
      _session = DateTime.now().microsecondsSinceEpoch.toString();
    }
  }

  Future<void> _finishRound() async {
    if (_finished) return;
    _questionWatch.stop();
    setState(() {
      _finished = true;
      _paused = false;
      _hintVisible = false;
    });
    unawaited(AudioService.playVictory());
    await _saveSession();
  }

  void _restart() {
    setState(() {
      _question = _generator.next();
      _hintFruitAsset = _randomFruit(previous: _hintFruitAsset);
      _remaining = _roundLength;
      _score = 0;
      _lives = 3;
      _answered = 0;
      _input = '';
      _feedback = null;
      _hinted = false;
      _checking = false;
      _finished = false;
      _paused = false;
      _hintVisible = false;
      _sessionSaved = false;
      _questionWatch
        ..reset()
        ..start();
    });
  }

  Future<void> _leaveGame() async {
    await _saveSession();
    if (mounted) Navigator.pop(context);
  }

  String _randomFruit({String? previous}) {
    final choices = AssetPaths.fruits
        .where((asset) => asset != previous)
        .toList();
    return choices[_generator.random.nextInt(choices.length)];
  }

  Future<void> _toggleMusic() async {
    final nextValue = !_musicEnabled;
    setState(() => _musicEnabled = nextValue);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('backgroundMusicEnabled', nextValue);
    widget.onMusicChanged?.call(nextValue);
  }

  void _showPause() {
    if (_finished || _hintVisible) return;
    setState(() => _paused = true);
    _syncWatch();
  }

  void _resume() {
    setState(() => _paused = false);
    _syncWatch();
  }

  void _showHint() {
    if (_finished || _checking) return;
    setState(() {
      _hinted = true;
      _hintVisible = true;
    });
    _syncWatch();
  }

  void _hideHint() {
    setState(() => _hintVisible = false);
    _syncWatch();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncWatch();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _questionWatch.stop();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(AudioService.playMusic(MusicScene.menu));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) {
      if (didPop) return;
      if (_finished) {
        _leaveGame();
      } else if (_hintVisible) {
        _hideHint();
      } else if (_paused) {
        _resume();
      } else {
        _showPause();
      }
    },
    child: Scaffold(
      backgroundColor: const Color(0xFFB8E6F5),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/adventure_ingame_ui/day_ingame_bg.jpg',
            fit: BoxFit.cover,
          ),
          Container(color: const Color(0x12FFFFFF)),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => Center(
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: 430,
                    height: 800,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                            child: _hintVisible
                                ? _buildHintView()
                                : _buildGameView(),
                          ),
                        ),
                        if (_paused) _buildPauseOverlay(),
                        if (_finished) _buildFinishedOverlay(),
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

  Widget _buildGameView() => Column(
    children: [
      SizedBox(
        height: 80,
        child: Row(
          children: [
            Expanded(
              flex: 5,
              child: _DayHudPanel(
                child: Text(
                  'TIME : ${_formatTime(_remaining)}',
                  style: const TextStyle(
                    color: Color(0xFFC80B08),
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: _HudPanel(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Score: $_score',
                        maxLines: 1,
                        style: const TextStyle(
                          color: Color(0xFF8D2D22),
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        3,
                        (index) => Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 1),
                          child: Image.asset(
                            index < _lives
                                ? 'assets/images/heart.png'
                                : 'assets/images/used_heart.png',
                            width: 20,
                            height: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Semantics(
              button: true,
              label: 'Pause game',
              child: InkWell(
                onTap: AudioService.tap(_showPause),
                borderRadius: BorderRadius.circular(40),
                child: Image.asset(
                  'assets/images/pause buttons/day.png',
                  width: 66,
                  height: 66,
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 4),
      SizedBox(
        height: 52,
        child: Row(
          children: [
            _StarStrip(score: _score),
            const Spacer(),
            Semantics(
              button: true,
              label: 'Show a hint',
              child: InkWell(
                onTap: AudioService.tap(_showHint),
                borderRadius: BorderRadius.circular(28),
                child: Image.asset(
                  'assets/images/hint_button.png',
                  width: 132,
                  height: 48,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 6),
      _SoftPanel(
        height: 126,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: Row(
            key: ValueKey(_question.fact),
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ImageNumber('${_question.a}', height: 96),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 15),
                child: Image.asset(
                  'assets/images/operation/multiplication.png',
                  width: 52,
                  height: 52,
                ),
              ),
              ImageNumber('${_question.b}', height: 96),
            ],
          ),
        ),
      ),
      const SizedBox(height: 7),
      _SoftPanel(
        height: 74,
        child: Row(
          children: [
            const SizedBox(width: 15),
            const Text(
              'ANSWER:',
              style: TextStyle(
                color: Color(0xFFC80B08),
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: _feedback != null
                      ? Text(
                          _feedback!,
                          key: ValueKey(_feedback),
                          style: TextStyle(
                            color: _feedback == 'GREAT!'
                                ? const Color(0xFF268B45)
                                : const Color(0xFFC80B08),
                            fontSize: 29,
                            fontWeight: FontWeight.w900,
                          ),
                        )
                      : ImageNumber(
                          _input,
                          key: ValueKey(_input),
                          height: 51,
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Expanded(child: _buildNumberPad()),
    ],
  );

  Widget _buildNumberPad() {
    const digits = [1, 2, 3, 4, 5, 6, 7, 8, 9, 0];
    return GridView.builder(
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 8,
        childAspectRatio: 1.31,
      ),
      itemCount: 12,
      itemBuilder: (context, index) {
        if (index == 9 || index == 11) return const SizedBox.shrink();
        final digit = index == 10 ? 0 : digits[index];
        return Semantics(
          button: true,
          label: '$digit',
          child: InkWell(
            onTap: _checking ? null : () => _enterDigit(digit),
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/images/boxpad_number.png',
                  fit: BoxFit.fill,
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Image.asset(
                    'assets/images/numbers/$digit.png',
                    fit: BoxFit.contain,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHintView() => Column(
    children: [
      SizedBox(
        height: 82,
        child: Row(
          children: [
            Semantics(
              button: true,
              label: 'Back to game',
              child: InkWell(
                onTap: AudioService.tap(_hideHint),
                child: Image.asset(
                  'assets/images/back_button.png',
                  width: 64,
                  height: 76,
                ),
              ),
            ),
            const Spacer(),
            SizedBox(
              width: 205,
              child: _DayHudPanel(
                child: const Text(
                  'HINT',
                  style: TextStyle(
                    color: Color(0xFFC80B08),
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
            const Spacer(),
            Image.asset(
              'assets/images/pause buttons/day.png',
              width: 62,
              height: 62,
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      Expanded(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
          decoration: BoxDecoration(
            color: const Color(0xFFFFE898),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: const Color(0xFFE4A126), width: 4),
            boxShadow: const [
              BoxShadow(
                color: Color(0x664A2A08),
                blurRadius: 4,
                offset: Offset(3, 5),
              ),
            ],
          ),
          child: Column(
            children: [
              Text(
                '${_question.a} groups of ${_question.b}',
                style: const TextStyle(
                  color: Color(0xFF82251D),
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 14),
              Expanded(child: _buildFruitGroups()),
              const Divider(color: Color(0xFFD88D1C), thickness: 3),
              const SizedBox(height: 10),
              ImageNumber(
                '${_question.a} × ${_question.b} = ${_question.answer}',
                height: 48,
              ),
              const SizedBox(height: 10),
              Text(
                'Count ${_question.b} in each group. Add every group to get ${_question.answer}.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF3C2A10),
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
    ],
  );

  Widget _buildFruitGroups() {
    final objectCount = _question.a * _question.b;
    final preferredSize = switch (objectCount) {
      <= 12 => 52.0,
      <= 24 => 42.0,
      <= 40 => 34.0,
      <= 72 => 27.0,
      _ => 20.0,
    };
    final fruitSize = min(preferredSize, 292 / _question.b).toDouble();
    final groupPadding = fruitSize >= 34 ? 8.0 : 6.0;
    final groupSpacing = fruitSize >= 34 ? 14.0 : 10.0;

    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 330,
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: groupSpacing,
            runSpacing: groupSpacing,
            children: List.generate(
              _question.a,
              (_) => Container(
                padding: EdgeInsets.all(groupPadding),
                decoration: BoxDecoration(
                  color: const Color(0x66FFFFFF),
                  borderRadius: BorderRadius.circular(fruitSize * .45),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(
                    _question.b,
                    (_) => Image.asset(
                      _hintFruitAsset,
                      width: fruitSize,
                      height: fruitSize,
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

  Widget _buildPauseOverlay() => Positioned.fill(
    child: Container(
      color: const Color(0x99F5D9E2),
      child: Center(
        child: SizedBox(
          width: 386,
          height: 610,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: Image.asset(
                  'assets/images/pause_hud/day_pause_hud.png',
                  fit: BoxFit.contain,
                ),
              ),
              Column(
                children: [
                  const SizedBox(height: 210),
                  _ImageActionButton(
                    asset: 'assets/images/restart_button.png',
                    label: 'Restart game',
                    onTap: _restart,
                  ),
                  const SizedBox(height: 5),
                  _ImageActionButton(
                    asset: 'assets/images/back_to_menu_button.png',
                    label: 'Back to menu',
                    onTap: _leaveGame,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'MUSIC',
                        style: TextStyle(
                          color: Color(0xFFC80B08),
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(width: 10),
                      InkWell(
                        onTap: AudioService.tap(_toggleMusic),
                        child: Image.asset(
                          _musicEnabled
                              ? 'assets/images/on_button.png'
                              : 'assets/images/off_button.png',
                          width: 94,
                          height: 48,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 38),
                  _ImageActionButton(
                    asset: 'assets/images/resume_button.png',
                    label: 'Resume game',
                    onTap: _resume,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _buildFinishedOverlay() => Positioned.fill(
    child: Container(
      color: const Color(0xB3F5D9E2),
      child: Center(
        child: Container(
          width: 330,
          padding: const EdgeInsets.fromLTRB(32, 38, 32, 36),
          decoration: BoxDecoration(
            color: const Color(0xFFFFE9B0),
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: const Color(0xFFE09A23), width: 4),
            boxShadow: const [
              BoxShadow(
                color: Color(0x774A2A08),
                blurRadius: 12,
                offset: Offset(4, 7),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _lives == 0 ? 'TRY AGAIN!' : "TIME'S UP!",
                style: const TextStyle(
                  color: Color(0xFFC80B08),
                  fontSize: 31,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              _StarStrip(score: _score, large: true),
              const SizedBox(height: 12),
              Text(
                'SCORE: $_score',
                style: const TextStyle(
                  color: Color(0xFF7F281D),
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                '$_answered questions answered',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 24),
              _ImageActionButton(
                asset: 'assets/images/restart_button.png',
                label: 'Restart game',
                onTap: _restart,
              ),
              const SizedBox(height: 10),
              _ImageActionButton(
                asset: 'assets/images/back_to_menu_button.png',
                label: 'Back to menu',
                onTap: _leaveGame,
              ),
            ],
          ),
        ),
      ),
    ),
  );

  static String _formatTime(int seconds) =>
      '${(seconds ~/ 60).toString().padLeft(2, '0')}:'
      '${(seconds % 60).toString().padLeft(2, '0')}';
}

class _HudPanel extends StatelessWidget {
  const _HudPanel({required this.child, this.width});

  final Widget child;
  final double? width;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: 68,
    alignment: Alignment.center,
    padding: const EdgeInsets.symmetric(horizontal: 8),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFF7EB), Color(0xFFFFD7D9)],
      ),
      borderRadius: BorderRadius.circular(21),
      border: Border.all(color: const Color(0xFFFF9BB5), width: 3),
      boxShadow: const [
        BoxShadow(color: Color(0x553F2618), blurRadius: 3, offset: Offset(2, 3)),
      ],
    ),
    child: child,
  );
}

class _DayHudPanel extends StatelessWidget {
  const _DayHudPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 74,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/pause_hud/day_timer_board_hud.png',
          fit: BoxFit.fill,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 8),
          child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: child)),
        ),
      ],
    ),
  );
}

class _SoftPanel extends StatelessWidget {
  const _SoftPanel({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    width: double.infinity,
    decoration: BoxDecoration(
      color: const Color(0xCFFFF0F2),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFFFB9C7), width: 2),
    ),
    child: child,
  );
}

class _StarStrip extends StatelessWidget {
  const _StarStrip({required this.score, this.large = false});

  final int score;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final earned = score >= 15 ? 3 : score >= 10 ? 2 : score >= 5 ? 1 : 0;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 12 : 8,
        vertical: large ? 7 : 4,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFFFD983),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF9D6B20), width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(
          3,
          (index) => Image.asset(
            index < earned
                ? 'assets/images/game_star/star.png'
                : 'assets/images/game_star/not_used_star.png',
            width: large ? 42 : 31,
            height: large ? 42 : 31,
          ),
        ),
      ),
    );
  }
}

class _ImageActionButton extends StatelessWidget {
  const _ImageActionButton({
    required this.asset,
    required this.label,
    required this.onTap,
  });

  final String asset;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: InkWell(
      onTap: AudioService.tap(onTap),
      borderRadius: BorderRadius.circular(24),
      child: Image.asset(asset, width: 225, height: 52, fit: BoxFit.contain),
    ),
  );
}
