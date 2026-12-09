import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/math_engine/question_generator.dart';
import '../../../core/services/audio_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../shared/models/question.dart';
import '../../../shared/models/student_progress.dart';
import '../../../shared/widgets/image_number.dart';

class FallingNumbersScreen extends StatefulWidget {
  const FallingNumbersScreen({super.key, this.onMusicChanged});

  final ValueChanged<bool>? onMusicChanged;

  @override
  State<FallingNumbersScreen> createState() => _FallingNumbersScreenState();
}

class _FallingNumbersScreenState extends State<FallingNumbersScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _roundSeconds = 120;
  static const _fallDuration = Duration(seconds: 8);
  static const _themes = ['spring', 'day', 'fall', 'night', 'snow'];

  final _generator = QuestionGenerator();
  final _store = LearningStore.instance;
  final _questionWatch = Stopwatch();
  late final AnimationController _fallController;
  late Question _question;
  late List<int> _choices;
  late String _session;
  Timer? _timer;
  int _themeIndex = 0;
  int _remaining = _roundSeconds;
  int _score = 0;
  int _lives = 3;
  int _answered = 0;
  int? _wrongChoice;
  bool _themeReady = false;
  bool _checking = false;
  bool _paused = false;
  bool _finished = false;
  bool _foreground = true;
  bool _musicEnabled = true;

  String get _theme => _themes[_themeIndex];
  String get _backgroundAsset =>
      'assets/images/adventure_ingame_ui/${_theme}_ingame_bg.jpg';
  String get _timerHudAsset =>
      'assets/images/pause_hud/${_theme}_timer_board_hud.png';
  String get _pauseHudAsset =>
      'assets/images/pause_hud/${_theme}_pause_hud.png';
  String get _pauseButtonAsset =>
      'assets/images/pause buttons/${_theme}.png';
  MusicScene get _musicScene => switch (_theme) {
    'fall' => MusicScene.fall,
    'night' => MusicScene.night,
    'snow' => MusicScene.snow,
    _ => MusicScene.day,
  };
  bool get _active =>
      _themeReady &&
      _foreground &&
      !_checking &&
      !_paused &&
      !_finished;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _session = DateTime.now().microsecondsSinceEpoch.toString();
    _question = _generator.next();
    _choices = _makeChoices(_question.answer);
    _fallController = AnimationController(vsync: this, duration: _fallDuration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _missedQuestion();
      });
    _prepareTheme();
  }

  Future<void> _prepareTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final previous = prefs.getInt('fallingNumbersTheme') ?? -1;
    final next = (previous + 1) % _themes.length;
    await prefs.setInt('fallingNumbersTheme', next);
    if (!mounted) return;
    setState(() {
      _themeIndex = next;
      _musicEnabled = prefs.getBool('backgroundMusicEnabled') ?? true;
      _themeReady = true;
    });
    unawaited(AudioService.playMusic(_musicScene));
    _startQuestion();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_active) return;
      if (_remaining <= 1) {
        setState(() => _remaining = 0);
        _finishRound();
      } else {
        setState(() => _remaining--);
      }
    });
  }

  List<int> _makeChoices(int answer) {
    final values = <int>{answer};
    while (values.length < 3) {
      values.add(max(1, answer + _generator.random.nextInt(19) - 9));
    }
    return values.toList()..shuffle(_generator.random);
  }

  void _startQuestion() {
    _questionWatch
      ..reset()
      ..start();
    _fallController
      ..reset()
      ..forward();
  }

  Future<void> _chooseAnswer(int answer) async {
    if (!_active) return;
    unawaited(AudioService.playClick());
    await _resolveQuestion(answer);
  }

  Future<void> _missedQuestion() async {
    if (!_active) return;
    await _resolveQuestion(null);
  }

  Future<void> _resolveQuestion(int? answer) async {
    if (_checking || _finished) return;
    _fallController.stop();
    _questionWatch.stop();
    final current = _question;
    final correct = answer == current.answer;
    final elapsed = _questionWatch.elapsedMilliseconds / 1000;
    setState(() {
      _checking = true;
      _answered++;
      if (correct) {
        _score++;
      } else {
        _lives--;
        _wrongChoice = answer;
      }
    });

    try {
      await _store.record(
        Attempt(
          question: current,
          given: answer,
          seconds: elapsed,
          mode: 'falling',
          session: _session,
          date: DateTime.now(),
        ),
      );
    } catch (_) {
      // Keep the round responsive if local storage is temporarily unavailable.
    }

    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted || _finished) return;
    if (_lives <= 0 || _remaining <= 0) {
      await _finishRound();
      return;
    }
    setState(() {
      _question = _generator.next();
      _choices = _makeChoices(_question.answer);
      _wrongChoice = null;
      _checking = false;
    });
    _startQuestion();
  }

  Future<void> _finishRound() async {
    if (_finished) return;
    _fallController.stop();
    _questionWatch.stop();
    setState(() {
      _finished = true;
      _paused = false;
    });
    unawaited(AudioService.playVictory());
    if (_answered > 0) {
      try {
        await _store.complete(_session);
      } catch (_) {
        // The result remains visible even if saving fails.
      }
    }
  }

  void _pause() {
    if (_finished || _paused) return;
    _fallController.stop();
    _questionWatch.stop();
    setState(() => _paused = true);
  }

  void _resume() {
    setState(() => _paused = false);
    if (_foreground && !_checking) {
      _questionWatch.start();
      _fallController.forward();
    }
  }

  void _restart() {
    setState(() {
      _session = DateTime.now().microsecondsSinceEpoch.toString();
      _question = _generator.next();
      _choices = _makeChoices(_question.answer);
      _remaining = _roundSeconds;
      _score = 0;
      _lives = 3;
      _answered = 0;
      _wrongChoice = null;
      _checking = false;
      _paused = false;
      _finished = false;
    });
    _startQuestion();
  }

  Future<void> _toggleMusic() async {
    final next = !_musicEnabled;
    setState(() => _musicEnabled = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('backgroundMusicEnabled', next);
    widget.onMusicChanged?.call(next);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_active) {
      _questionWatch.start();
      _fallController.forward();
    } else {
      _questionWatch.stop();
      _fallController.stop();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _fallController.dispose();
    _questionWatch.stop();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(AudioService.playMusic(MusicScene.menu));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _paused || _finished,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) _pause();
    },
    child: Scaffold(
      backgroundColor: Colors.black,
      body: !_themeReady
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(_backgroundAsset, fit: BoxFit.cover),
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
                              Positioned.fill(child: _buildGame()),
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

  Widget _buildGame() => Padding(
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
    child: Column(
      children: [
        SizedBox(
          height: 82,
          child: Row(
            children: [
              SizedBox(
                width: 82,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset(
                      'assets/images/game_star/star.png',
                      width: 42,
                      height: 42,
                    ),
                    Text(
                      '$_score',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        shadows: [Shadow(color: Colors.black, blurRadius: 5)],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: _buildTimerHud()),
              const SizedBox(width: 7),
              Semantics(
                button: true,
                label: 'Pause falling numbers',
                child: InkWell(
                  onTap: AudioService.tap(_pause),
                  child: Image.asset(
                    _pauseButtonAsset,
                    width: 64,
                    height: 64,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 5),
        AnimatedBuilder(
          animation: _fallController,
          builder: (context, child) {
            final danger = _fallController.value >= .75;
            return _DangerBar(
              remaining: 1 - _fallController.value,
              danger: danger,
            );
          },
        ),
        const SizedBox(height: 8),
        Expanded(child: _buildDropZone()),
        const SizedBox(height: 10),
        SizedBox(height: 112, child: _buildChoices()),
      ],
    ),
  );

  Widget _buildTimerHud() => SizedBox(
    height: 80,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(_timerHudAsset, fit: BoxFit.fill),
        Padding(
          padding: const EdgeInsets.fromLTRB(30, 14, 30, 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  3,
                  (index) => Image.asset(
                    index < _lives
                        ? 'assets/images/heart.png'
                        : 'assets/images/used_heart.png',
                    width: 19,
                    height: 19,
                  ),
                ),
              ),
              Text(
                _formatTime(_remaining),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _buildDropZone() => Container(
    decoration: BoxDecoration(
      color: const Color(0x33051336),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: const Color(0x33000000), width: 3),
    ),
    child: LayoutBuilder(
      builder: (context, constraints) => AnimatedBuilder(
        animation: _fallController,
        builder: (context, child) {
          final travel = max(0.0, constraints.maxHeight - 120);
          return Stack(
            children: [
              Positioned(
                top: 12 + travel * _fallController.value,
                left: 0,
                right: 0,
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 150),
                  scale: _checking ? .92 : 1,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ImageNumber('${_question.a}', height: 92),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Image.asset(
                          'assets/images/operation/multiplication.png',
                          width: 48,
                          height: 48,
                        ),
                      ),
                      ImageNumber('${_question.b}', height: 92),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 14,
                right: 14,
                bottom: 6,
                child: Container(
                  height: 5,
                  decoration: BoxDecoration(
                    color: _fallController.value >= .75
                        ? Colors.red
                        : Colors.green,
                    borderRadius: BorderRadius.circular(4),
                    boxShadow: const [
                      BoxShadow(color: Colors.black54, blurRadius: 4),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _buildChoices() => Row(
    children: [
      for (var index = 0; index < _choices.length; index++) ...[
        if (index > 0) const SizedBox(width: 10),
        Expanded(
          child: Semantics(
            button: true,
            label: 'Answer ${_choices[index]}',
            child: InkWell(
              onTap: _active ? () => _chooseAnswer(_choices[index]) : null,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColorFiltered(
                    colorFilter: _wrongChoice == _choices[index]
                        ? const ColorFilter.mode(
                            Color(0xFFFF6868),
                            BlendMode.modulate,
                          )
                        : const ColorFilter.mode(
                            Colors.transparent,
                            BlendMode.dst,
                          ),
                    child: Image.asset(
                      'assets/images/boxpad_number.png',
                      fit: BoxFit.fill,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: ImageNumber('${_choices[index]}', height: 76),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ],
  );

  Widget _buildPauseOverlay() => _FallingOverlay(
    frameAsset: _pauseHudAsset,
    child: Stack(
      children: [
        Positioned(
          top: 215,
          left: 0,
          right: 0,
          child: Center(
            child: _FallingWideButton(
              asset: 'assets/images/restart_button.png',
              label: 'Restart falling numbers',
              onTap: _restart,
            ),
          ),
        ),
        Positioned(
          top: 275,
          left: 0,
          right: 0,
          child: Center(
            child: _FallingWideButton(
              asset: 'assets/images/back_to_menu_button.png',
              label: 'Back to mini games',
              onTap: () => Navigator.pop(context),
            ),
          ),
        ),
        Positioned(
          top: 335,
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'MUSIC',
                style: TextStyle(
                  color: Color(0xFFB61512),
                  fontSize: 22,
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
                  width: 92,
                  height: 48,
                ),
              ),
            ],
          ),
        ),
        Positioned(
          // The HUD PNG has transparent space below its visible wooden frame.
          bottom: 144,
          left: 0,
          right: 0,
          child: Center(
            child: _FallingWideButton(
              asset: 'assets/images/resume_button.png',
              label: 'Resume falling numbers',
              onTap: _resume,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buildFinishedOverlay() => _FallingOverlay(
    frameAsset: _pauseHudAsset,
    child: Stack(
      children: [
        Positioned(
          top: 215,
          left: 30,
          right: 30,
          child: Text(
            _lives == 0 ? 'TRY AGAIN!' : "TIME'S UP!",
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFFB61512),
              fontSize: 25,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        Positioned(
          top: 245,
          left: 30,
          right: 30,
          child: Text(
            'SCORE\n$_score',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFFB61512),
              fontSize: 28,
              height: 1.2,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        Positioned(
          top: 320,
          left: 0,
          right: 0,
          child: Center(
            child: _FallingWideButton(
              asset: 'assets/images/restart_button.png',
              label: 'Play falling numbers again',
              onTap: _restart,
            ),
          ),
        ),
        Positioned(
          bottom: 195,
          left: 0,
          right: 0,
          child: Center(
            child: _FallingWideButton(
              asset: 'assets/images/back_to_menu_button.png',
              label: 'Back to mini games',
              onTap: () => Navigator.pop(context),
            ),
          ),
        ),
      ],
    ),
  );

  static String _formatTime(int seconds) =>
      '${(seconds ~/ 60).toString().padLeft(2, '0')}:'
      '${(seconds % 60).toString().padLeft(2, '0')}';
}

class _DangerBar extends StatelessWidget {
  const _DangerBar({required this.remaining, required this.danger});

  final double remaining;
  final bool danger;

  @override
  Widget build(BuildContext context) => Container(
    height: 31,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: const Color(0xFFFFE89C),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFF9B651E), width: 3),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: remaining.clamp(0, 1),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: danger
                    ? const [Color(0xFFFF6B55), Color(0xFFD51D18)]
                    : const [Color(0xFF9DFF63), Color(0xFF36AE36)],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _FallingOverlay extends StatelessWidget {
  const _FallingOverlay({required this.frameAsset, required this.child});

  final String frameAsset;
  final Widget child;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: Container(
      color: const Color(0x990B1530),
      child: SafeArea(
        minimum: const EdgeInsets.all(8),
        child: Center(
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: 390,
              height: 620,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Image.asset(frameAsset, fit: BoxFit.contain),
                  ),
                  Positioned.fill(child: child),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _FallingWideButton extends StatelessWidget {
  const _FallingWideButton({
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
      child: Image.asset(asset, width: 232, height: 54, fit: BoxFit.contain),
    ),
  );
}
