import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/math_engine/question_generator.dart';
import '../../../core/services/audio_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../shared/models/question.dart';
import '../../../shared/models/student_progress.dart';
import '../../../shared/widgets/image_number.dart';

class MatchingCardsScreen extends StatefulWidget {
  const MatchingCardsScreen({super.key, this.onMusicChanged});

  final ValueChanged<bool>? onMusicChanged;

  @override
  State<MatchingCardsScreen> createState() => _MatchingCardsScreenState();
}

class _MatchingCardsScreenState extends State<MatchingCardsScreen>
    with WidgetsBindingObserver {
  static const _roundLength = 120;
  static const _theme = 'fall';

  final _generator = QuestionGenerator();
  final _store = LearningStore.instance;
  final _watch = Stopwatch();
  final List<Question> _facts = [];
  final Set<int> _matchedPairs = {};
  final Set<int> _assistedPairs = {};

  late List<_MatchTile> _tiles;
  String _session = DateTime.now().microsecondsSinceEpoch.toString();
  Timer? _timer;
  int _remaining = _roundLength;
  int? _selectedTile;
  Set<int> _wrongTiles = {};
  bool _busy = false;
  bool _paused = false;
  bool _finished = false;
  bool _foreground = true;
  bool _musicEnabled = true;

  String get _backgroundAsset =>
      'assets/images/adventure_ingame_ui/${_theme}_ingame_bg.jpg';
  String get _timerHudAsset =>
      'assets/images/pause_hud/${_theme}_timer_board_hud.png';
  String get _pauseHudAsset =>
      'assets/images/pause_hud/${_theme}_pause_hud.png';
  String get _pauseButtonAsset =>
      'assets/images/pause buttons/${_theme}.png';
  bool get _active => _foreground && !_busy && !_paused && !_finished;

  @override
  void initState() {
    super.initState();
    unawaited(AudioService.playMusic(MusicScene.fall));
    WidgetsBinding.instance.addObserver(this);
    _createBoard();
    _loadPreferences();
    _watch.start();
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

  void _createBoard() {
    _facts.clear();
    while (_facts.length < 6) {
      final question = _generator.next();
      if (_facts.every((fact) => fact.answer != question.answer)) {
        _facts.add(question);
      }
    }
    _tiles = [
      for (var pair = 0; pair < _facts.length; pair++) ...[
        _MatchTile(pair: pair, question: _facts[pair], isFact: true),
        _MatchTile(pair: pair, question: _facts[pair], isFact: false),
      ],
    ]..shuffle(_generator.random);
  }

  Future<void> _loadPreferences() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _musicEnabled = preferences.getBool('backgroundMusicEnabled') ?? true;
    });
  }

  Future<void> _chooseTile(int index) async {
    if (!_active || _matchedPairs.contains(_tiles[index].pair)) return;
    unawaited(AudioService.playClick());

    if (_selectedTile == null) {
      setState(() => _selectedTile = index);
      return;
    }
    if (_selectedTile == index) return;

    final firstIndex = _selectedTile!;
    final first = _tiles[firstIndex];
    final second = _tiles[index];
    final correct = first.pair == second.pair && first.isFact != second.isFact;
    final factTile = first.isFact ? first : (second.isFact ? second : null);
    final answerTile = !first.isFact ? first : (!second.isFact ? second : null);

    _watch.stop();
    setState(() {
      _busy = true;
      if (!correct) {
        _wrongTiles = {firstIndex, index};
        _assistedPairs.add(first.pair);
      }
    });

    if (factTile != null && answerTile != null) {
      try {
        await _store.record(
          Attempt(
            question: factTile.question,
            given: answerTile.question.answer,
            seconds: _watch.elapsedMilliseconds / 1000,
            mode: 'matching',
            session: _session,
            date: DateTime.now(),
            hinted: _assistedPairs.contains(factTile.pair),
          ),
        );
      } catch (_) {
        // Keep the game responsive if local progress cannot be saved.
      }
    }

    if (!mounted) return;
    await Future<void>.delayed(Duration(milliseconds: correct ? 260 : 650));
    if (!mounted || _finished) return;

    setState(() {
      if (correct) _matchedPairs.add(first.pair);
      _selectedTile = null;
      _wrongTiles = {};
      _busy = false;
    });
    _watch
      ..reset()
      ..start();

    if (_matchedPairs.length == _facts.length) await _finishRound();
  }

  Future<void> _finishRound() async {
    if (_finished) return;
    _watch.stop();
    setState(() {
      _finished = true;
      _paused = false;
    });
    unawaited(AudioService.playVictory());
    if (_matchedPairs.isNotEmpty) {
      try {
        await _store.complete(_session);
      } catch (_) {
        // The result HUD remains available if local saving fails.
      }
    }
  }

  void _pause() {
    if (_finished || _paused) return;
    _watch.stop();
    setState(() => _paused = true);
  }

  void _resume() {
    setState(() => _paused = false);
    if (_foreground && !_busy) _watch.start();
  }

  void _restart() {
    setState(() {
      _session = DateTime.now().microsecondsSinceEpoch.toString();
      _remaining = _roundLength;
      _selectedTile = null;
      _wrongTiles = {};
      _matchedPairs.clear();
      _assistedPairs.clear();
      _busy = false;
      _paused = false;
      _finished = false;
      _createBoard();
    });
    _watch
      ..reset()
      ..start();
  }

  Future<void> _toggleMusic() async {
    final next = !_musicEnabled;
    setState(() => _musicEnabled = next);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool('backgroundMusicEnabled', next);
    widget.onMusicChanged?.call(next);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_active) {
      _watch.start();
    } else {
      _watch.stop();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _watch.stop();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(AudioService.playMusic(MusicScene.menu));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) {
      if (didPop) return;
      if (_paused) {
        _resume();
      } else if (_finished) {
        Navigator.pop(context);
      } else {
        _pause();
      }
    },
    child: Scaffold(
      backgroundColor: const Color(0xFFB65B25),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(_backgroundAsset, fit: BoxFit.cover),
          Container(color: const Color(0x0A7B2400)),
          SafeArea(
            child: Center(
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
        ],
      ),
    ),
  );

  Widget _buildGame() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
    child: Column(
      children: [
        SizedBox(
          height: 66,
          child: Center(
            child: Semantics(
              button: true,
              label: 'Pause matching cards',
              child: InkWell(
                onTap: AudioService.tap(_pause),
                borderRadius: BorderRadius.circular(40),
                child: Image.asset(
                  _pauseButtonAsset,
                  width: 68,
                  height: 68,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          width: 330,
          height: 142,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(_timerHudAsset, fit: BoxFit.fill),
              Padding(
                padding: const EdgeInsets.fromLTRB(55, 25, 55, 23),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _formatTime(_remaining),
                      style: const TextStyle(
                        color: Color(0xFFC80B08),
                        fontSize: 27,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'PAIRS ${_matchedPairs.length}/6',
                      style: const TextStyle(
                        color: Color(0xFFC80B08),
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 17, 16, 15),
            decoration: BoxDecoration(
              color: const Color(0x25FF7A28),
              borderRadius: BorderRadius.circular(34),
              border: Border.all(color: const Color(0xFFFF3E19), width: 3),
            ),
            child: GridView.builder(
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 13,
                mainAxisSpacing: 13,
                childAspectRatio: .94,
              ),
              itemCount: _tiles.length,
              itemBuilder: (context, index) => _buildTile(index),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buildTile(int index) {
    final tile = _tiles[index];
    final matched = _matchedPairs.contains(tile.pair);
    final selected = _selectedTile == index;
    final wrong = _wrongTiles.contains(index);

    return AnimatedOpacity(
      opacity: matched ? .28 : 1,
      duration: const Duration(milliseconds: 220),
      child: Semantics(
        button: true,
        label: tile.isFact
            ? 'Card ${tile.question.a} times ${tile.question.b}'
            : 'Card answer ${tile.question.answer}',
        child: InkWell(
          onTap: matched ? null : () => _chooseTile(index),
          borderRadius: BorderRadius.circular(18),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(19),
              border: Border.all(
                color: wrong
                    ? const Color(0xFFD82020)
                    : selected
                    ? const Color(0xFF46B941)
                    : Colors.transparent,
                width: 4,
              ),
              boxShadow: selected
                  ? const [
                      BoxShadow(
                        color: Color(0x9946B941),
                        blurRadius: 9,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset('assets/images/boxpad_number.png', fit: BoxFit.fill),
                Padding(
                  padding: const EdgeInsets.all(7),
                  child: tile.isFact
                      ? Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ImageNumber(
                                  '${tile.question.a}',
                                  height: 150,
                                ),
                                const SizedBox(width: 0),
                                Image.asset(
                                'assets/images/operation/multiplication.png',
                                  width: 100,
                                  height: 100,
                                ),
                                const SizedBox(width: 0),
                                ImageNumber(
                                  '${tile.question.b}',
                                  height: 150,
                                ),
                              ],
                            ),
                          ),
                        )
                      : Center(
                          child: ImageNumber(
                            '${tile.question.answer}',
                            height: 82,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPauseOverlay() => _MatchingOverlay(
    frameAsset: _pauseHudAsset,
    child: Stack(
      children: [
        Positioned(
          top: 195,
          left: 0,
          right: 0,
          child: Center(
            child: _MatchingWideButton(
              asset: 'assets/images/restart_button.png',
              label: 'Restart matching cards',
              onTap: _restart,
            ),
          ),
        ),
        Positioned(
          top: 250,
          left: 0,
          right: 0,
          child: Center(
            child: _MatchingWideButton(
              asset: 'assets/images/back_to_menu_button.png',
              label: 'Back to mini games',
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
                  height: 48,
                  fit: BoxFit.contain,
                ),
              ),
            ],
          ),
        ),
        Positioned(
          bottom: 150,
          left: 0,
          right: 0,
          child: Center(
            child: _MatchingWideButton(
              asset: 'assets/images/resume_button.png',
              label: 'Resume matching cards',
              onTap: _resume,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buildFinishedOverlay() => _MatchingOverlay(
    frameAsset: _pauseHudAsset,
    child: Stack(
      children: [
        Positioned(
          top: 190,
          left: 24,
          right: 24,
          child: Text(
            _matchedPairs.length == 6 ? 'ALL MATCHED!' : "TIME'S UP!",
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFFB61512),
              fontSize: 27,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        Positioned(
          top: 228,
          left: 24,
          right: 24,
          child: Text(
            'PAIRS\n${_matchedPairs.length}/6',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFFB61512),
              fontSize: 27,
              height: 1.15,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        Positioned(
          top: 300,
          left: 0,
          right: 0,
          child: Center(
            child: _MatchingWideButton(
              asset: 'assets/images/restart_button.png',
              label: 'Play matching cards again',
              onTap: _restart,
            ),
          ),
        ),
        Positioned(
          bottom: 215,
          left: 0,
          right: 0,
          child: Center(
            child: _MatchingWideButton(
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

class _MatchTile {
  const _MatchTile({
    required this.pair,
    required this.question,
    required this.isFact,
  });

  final int pair;
  final Question question;
  final bool isFact;
}

class _MatchingOverlay extends StatelessWidget {
  const _MatchingOverlay({required this.frameAsset, required this.child});

  final String frameAsset;
  final Widget child;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: Container(
      color: const Color(0xA35D210D),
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

class _MatchingWideButton extends StatelessWidget {
  const _MatchingWideButton({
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
