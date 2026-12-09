import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/audio_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../shared/models/question.dart';
import '../../../shared/models/student_progress.dart';
import '../../../shared/widgets/image_number.dart';
import '../controllers/adventure_controller.dart';
import '../models/adventure_level.dart';

enum _AdventurePhase { intro, playing, paused, result }

class AdventureGameScreen extends StatefulWidget {
  const AdventureGameScreen({
    super.key,
    required this.level,
    required this.controller,
    this.onMusicChanged,
  });

  final AdventureLevel level;
  final AdventureController controller;
  final ValueChanged<bool>? onMusicChanged;

  @override
  State<AdventureGameScreen> createState() => _AdventureGameScreenState();
}

class _AdventureGameScreenState extends State<AdventureGameScreen>
    with WidgetsBindingObserver {
  final _random = Random();
  final _watch = Stopwatch();
  final _store = LearningStore.instance;
  late Question _question;
  late String _session;
  _AdventurePhase _phase = _AdventurePhase.intro;
  _AdventurePhase _phaseBeforePause = _AdventurePhase.playing;
  String _input = '';
  String? _feedback;
  int _correct = 0;
  int _lives = 3;
  int _resultStars = 0;
  bool _checking = false;
  bool _musicEnabled = true;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    unawaited(AudioService.playMusic(_musicScene));
    WidgetsBinding.instance.addObserver(this);
    _session = DateTime.now().microsecondsSinceEpoch.toString();
    _question = _newQuestion();
    _loadMusic();
  }

  MusicScene get _musicScene => switch (widget.level.season) {
    AdventureSeason.fall => MusicScene.fall,
    AdventureSeason.night => MusicScene.night,
    AdventureSeason.snow => MusicScene.snow,
    _ => MusicScene.day,
  };

  Question _newQuestion() {
    final table = 1 + _random.nextInt(widget.level.tableCeiling);
    return Question(table, 1 + _random.nextInt(12));
  }

  Future<void> _loadMusic() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _musicEnabled = prefs.getBool('backgroundMusicEnabled') ?? true;
      });
    }
  }

  void _startLevel() {
    setState(() {
      _phase = _AdventurePhase.playing;
      _watch
        ..reset()
        ..start();
    });
  }

  void _enterDigit(int digit) {
    if (_phase != _AdventurePhase.playing || _checking) return;
    unawaited(AudioService.playClick());
    final digitCount = _question.answer.toString().length;
    if (_input.length >= digitCount) return;
    setState(() => _input += '$digit');
    if (_input.length == digitCount) _checkAnswer(int.parse(_input));
  }

  Future<void> _checkAnswer(int answer) async {
    if (_checking || _phase != _AdventurePhase.playing) return;
    _watch.stop();
    final current = _question;
    final correct = answer == current.answer;
    final elapsed = _watch.elapsedMilliseconds / 1000;
    setState(() {
      _checking = true;
      if (correct) {
        _correct++;
        _feedback = 'GREAT!';
      } else {
        _lives--;
        _feedback = '${current.answer}';
      }
    });

    try {
      await _store.record(
        Attempt(
          question: current,
          given: answer,
          seconds: elapsed,
          mode: 'adventure',
          session: _session,
          date: DateTime.now(),
        ),
      );
    } catch (_) {
      // Continue playing if local persistence is temporarily unavailable.
    }

    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    if (_correct >= 5) {
      await _finish(won: true);
    } else if (_lives <= 0) {
      await _finish(won: false);
    } else {
      setState(() {
        _question = _newQuestion();
        _input = '';
        _feedback = null;
        _checking = false;
        _watch
          ..reset()
          ..start();
      });
    }
  }

  Future<void> _finish({required bool won}) async {
    _watch.stop();
    final stars = won ? _lives.clamp(1, 3) : 0;
    setState(() {
      _resultStars = stars;
      _phase = _AdventurePhase.result;
      _checking = false;
    });
    if (won) unawaited(AudioService.playVictory());
    try {
      await _store.complete(_session);
      if (won) {
        await widget.controller.completeLevel(widget.level.number, stars);
      }
    } catch (_) {
      // Results remain playable even if the device cannot save immediately.
    }
  }

  void _restart() {
    setState(() {
      _session = DateTime.now().microsecondsSinceEpoch.toString();
      _question = _newQuestion();
      _phase = _AdventurePhase.intro;
      _input = '';
      _feedback = null;
      _correct = 0;
      _lives = 3;
      _resultStars = 0;
      _checking = false;
      _watch.reset();
    });
  }

  void _pause() {
    if (_phase != _AdventurePhase.playing) return;
    _watch.stop();
    setState(() {
      _phaseBeforePause = _phase;
      _phase = _AdventurePhase.paused;
    });
  }

  void _resume() {
    setState(() => _phase = _phaseBeforePause);
    if (_foreground && !_checking) _watch.start();
  }

  Future<void> _toggleMusic() async {
    final enabled = !_musicEnabled;
    setState(() => _musicEnabled = enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('backgroundMusicEnabled', enabled);
    widget.onMusicChanged?.call(enabled);
  }

  void _nextLevel() {
    if (_resultStars == 0 || widget.level.number >= 40) {
      _restart();
      return;
    }
    Navigator.pushReplacement<void, void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => AdventureGameScreen(
          level: AdventureLevel.fromNumber(widget.level.number + 1),
          controller: widget.controller,
          onMusicChanged: widget.onMusicChanged,
        ),
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground &&
        _phase == _AdventurePhase.playing &&
        !_checking) {
      _watch.start();
    } else {
      _watch.stop();
    }
  }

  @override
  void dispose() {
    _watch.stop();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _phase != _AdventurePhase.playing,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) _pause();
    },
    child: Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(widget.level.backgroundAsset, fit: BoxFit.cover),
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
                        Positioned.fill(child: _buildGameBoard()),
                        if (_phase == _AdventurePhase.intro)
                          _buildIntroOverlay(),
                        if (_phase == _AdventurePhase.paused)
                          _buildPauseOverlay(),
                        if (_phase == _AdventurePhase.result)
                          _buildResultOverlay(),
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

  Widget _buildGameBoard() => Padding(
    padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
    child: Column(
      children: [
        SizedBox(
          height: 80,
          child: Row(
            children: [
              SizedBox(
                width: 205,
                height: 70,
                child: _SeasonHud(
                  asset: widget.level.timerHudAsset,
                  child: Text(
                    'LEVEL ${widget.level.number}',
                    style: const TextStyle(
                      color: Color(0xFFB61512),
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _AdventureHud(
                width: 112,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'SCORE $_correct/5',
                      style: const TextStyle(
                        color: Color(0xFF8D2D22),
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        3,
                        (index) => Image.asset(
                          index < _lives
                              ? 'assets/images/heart.png'
                              : 'assets/images/used_heart.png',
                          width: 20,
                          height: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Semantics(
                button: true,
                label: 'Pause adventure',
                child: InkWell(
                  onTap: AudioService.tap(_pause),
                  child: Image.asset(
                    widget.level.pauseButtonAsset,
                    width: 62,
                    height: 62,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        _AdventurePanel(
          height: 174,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ImageNumber('${_question.a}', height: 112),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Image.asset(
                  'assets/images/operation/multiplication.png',
                  width: 56,
                  height: 56,
                ),
              ),
              ImageNumber('${_question.b}', height: 112),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _AdventurePanel(
          height: 82,
          child: Row(
            children: [
              const SizedBox(width: 16),
              const Text(
                'ANSWER:',
                style: TextStyle(
                  color: Color(0xFFB61512),
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Expanded(
                child: Center(
                  child: _feedback == null
                      ? ImageNumber(_input, height: 54)
                      : Text(
                          _feedback!,
                          style: TextStyle(
                            color: _feedback == 'GREAT!'
                                ? Colors.green.shade700
                                : const Color(0xFFB61512),
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Expanded(child: _buildNumberPad()),
      ],
    ),
  );

  Widget _buildNumberPad() {
    const digits = [1, 2, 3, 4, 5, 6, 7, 8, 9, 0];
    return GridView.builder(
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 9,
        childAspectRatio: 1.4,
      ),
      itemCount: 12,
      itemBuilder: (context, index) {
        if (index == 9 || index == 11) return const SizedBox.shrink();
        final digit = index == 10 ? 0 : digits[index];
        return Semantics(
          button: true,
          label: 'Adventure number $digit',
          child: InkWell(
            onTap: _checking ? null : () => _enterDigit(digit),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset('assets/images/boxpad_number.png', fit: BoxFit.fill),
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

  Widget _buildIntroOverlay() => _SeasonOverlay(
    frameAsset: widget.level.pauseAsset,
    child: Stack(
      children: [
        Positioned(
          top: 185,
          left: 0,
          right: 0,
          child: Center(
            child: ImageNumber('${widget.level.number}', height: 92),
          ),
        ),
        const Positioned(
          top: 270,
          left: 0,
          right: 0,
          child: _ResultStars(stars: 0),
        ),
        Positioned(
          top: 325,
          left: 0,
          right: 0,
          child: Text(
            widget.level.seasonName.toUpperCase(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF8D2D22),
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        Positioned(
          bottom: 130,
          left: 0,
          right: 0,
          child: Center(
            child: _RoundImageButton(
              asset: 'assets/images/play_button.png',
              label: 'Start adventure level',
              onTap: _startLevel,
              size: 88,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buildPauseOverlay() => _SeasonOverlay(
    frameAsset: widget.level.pauseAsset,
    child: Stack(
      children: [
        Positioned(
          top: 200,
          left: 0,
          right: 0,
          child: Center(
            child: _WideImageButton(
              asset: 'assets/images/restart_button.png',
              label: 'Restart adventure level',
              onTap: _restart,
            ),
          ),
        ),
        Positioned(
          top: 250,
          left: 0,
          right: 0,
          child: Center(
            child: _WideImageButton(
              asset: 'assets/images/back_to_menu_button.png',
              label: 'Back to adventure map',
              onTap: () => Navigator.pop(context),
            ),
          ),
        ),
        Positioned(
          top: 315,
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
                  height: 60,
                ),
              ),
            ],
          ),
        ),
        Positioned(
          bottom: 145,
          left: 0,
          right: 0,
          child: Center(
            child: _WideImageButton(
              asset: 'assets/images/resume_button.png',
              label: 'Resume adventure',
              onTap: _resume,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buildResultOverlay() => _SeasonOverlay(
    frameAsset: widget.level.pauseAsset,
    child: Column(
      children: [
        const SizedBox(height: 195),
        Text(
          _resultStars > 0 ? 'LEVEL COMPLETE!' : 'TRY AGAIN!',
          style: const TextStyle(
            color: Color(0xFFB61512),
            fontSize: 24,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 12),
        _ResultStars(stars: _resultStars),
        const SizedBox(height: 12),
        Text(
          'SCORE\n$_correct / 5',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFFB61512),
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
        const Spacer(),
        _RoundImageButton(
          asset: 'assets/images/play_button.png',
          label: _resultStars > 0 && widget.level.number < 40
              ? 'Next adventure level'
              : 'Play adventure level again',
          onTap: _nextLevel,
          size: 82,
        ),
        const SizedBox(height: 20),
        _WideImageButton(
          asset: 'assets/images/back_to_menu_button.png',
          label: 'Back to adventure map',
          onTap: () => Navigator.pop(context),
        ),
        const SizedBox(height: 62),
      ],
    ),
  );
}

class _SeasonOverlay extends StatelessWidget {
  const _SeasonOverlay({required this.frameAsset, required this.child});

  final String frameAsset;
  final Widget child;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: Container(
      color: const Color(0x99F5D9E2),
      child: Center(
        child: SizedBox(
          width: 390,
          height: 620,
          child: Stack(
            children: [
              Positioned.fill(child: Image.asset(frameAsset, fit: BoxFit.contain)),
              Positioned.fill(child: child),
            ],
          ),
        ),
      ),
    ),
  );
}

class _AdventureHud extends StatelessWidget {
  const _AdventureHud({required this.child, this.width});
  final Widget child;
  final double? width;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: 64,
    alignment: Alignment.center,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(
      color: const Color(0xEFFFF0D0),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0xFFE0A13A), width: 3),
      boxShadow: const [
        BoxShadow(color: Color(0x55000000), blurRadius: 4, offset: Offset(2, 3)),
      ],
    ),
    child: child,
  );
}

class _SeasonHud extends StatelessWidget {
  const _SeasonHud({required this.asset, required this.child});

  final String asset;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 75,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(asset, fit: BoxFit.contain),
        Padding(
          padding: const EdgeInsets.fromLTRB(30, 14, 30, 8),
          child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: child)),
        ),
      ],
    ),
  );
}

class _AdventurePanel extends StatelessWidget {
  const _AdventurePanel({required this.height, required this.child});
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    height: height,
    decoration: BoxDecoration(
      color: const Color(0xDFFFF0DA),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: const Color(0xFFE0A13A), width: 3),
    ),
    child: child,
  );
}

class _ResultStars extends StatelessWidget {
  const _ResultStars({required this.stars});
  final int stars;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: List.generate(
      3,
      (index) => Image.asset(
        index < stars
            ? 'assets/images/game_star/star.png'
            : 'assets/images/game_star/not_used_star.png',
        width: 58,
        height: 58,
      ),
    ),
  );
}

class _RoundImageButton extends StatelessWidget {
  const _RoundImageButton({
    required this.asset,
    required this.label,
    required this.onTap,
    required this.size,
  });
  final String asset;
  final String label;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: InkWell(
      onTap: AudioService.tap(onTap),
      child: Image.asset(asset, width: size, height: size),
    ),
  );
}

class _WideImageButton extends StatelessWidget {
  const _WideImageButton({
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
