import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/audio_service.dart';
import '../../../shared/widgets/image_number.dart';
import '../controllers/adventure_controller.dart';
import '../models/adventure_level.dart';
import 'adventure_game_screen.dart';

class AdventureMapScreen extends StatefulWidget {
  const AdventureMapScreen({super.key, this.onMusicChanged});

  final ValueChanged<bool>? onMusicChanged;

  @override
  State<AdventureMapScreen> createState() => _AdventureMapScreenState();
}

class _AdventureMapScreenState extends State<AdventureMapScreen> {
  late final AdventureController _controller;
  late int _chapter;

  static const _nodePositions = <Offset>[
    Offset(.50, .91),
    Offset(.69, .83),
    Offset(.38, .74),
    Offset(.66, .66),
    Offset(.37, .57),
    Offset(.67, .49),
    Offset(.36, .41),
    Offset(.67, .34),
    Offset(.39, .255),
    Offset(.63, .17),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AdventureController();
    _chapter = ((_controller.highestUnlocked - 1) ~/ 10).clamp(0, 3);
    unawaited(AudioService.playMusic(_sceneForChapter(_chapter)));
  }

  MusicScene _sceneForChapter(int chapter) => switch (chapter) {
    1 => MusicScene.fall,
    2 => MusicScene.night,
    3 => MusicScene.snow,
    _ => MusicScene.day,
  };

  Future<void> _openLevel(int number) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => AdventureGameScreen(
          level: AdventureLevel.fromNumber(number),
          controller: _controller,
          onMusicChanged: widget.onMusicChanged,
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      _chapter = ((_controller.highestUnlocked - 1) ~/ 10).clamp(0, 3);
    });
    unawaited(AudioService.playMusic(_sceneForChapter(_chapter)));
  }

  void _changeChapter(int delta) {
    final next = (_chapter + delta).clamp(0, 3);
    if (next != _chapter) {
      setState(() => _chapter = next);
      unawaited(AudioService.playMusic(_sceneForChapter(next)));
    }
  }

  @override
  void dispose() {
    unawaited(AudioService.playMusic(MusicScene.menu));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chapter = AdventureChapter.all[_chapter];
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(chapter.mapAsset, fit: BoxFit.cover),
          Container(color: const Color(0x08000000)),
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
                        for (var index = 0; index < 10; index++)
                          _levelNode(
                            chapter.firstLevel + index,
                            _nodePositions[index],
                          ),
                        Positioned(
                          top: 10,
                          left: 10,
                          child: Semantics(
                            button: true,
                            label: 'Back to mini games',
                            child: InkWell(
                              onTap: AudioService.tap(
                                () => Navigator.pop(context),
                              ),
                              child: Image.asset(
                                'assets/images/back_button.png',
                                width: 54,
                                height: 66,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 15,
                          left: 120,
                          right: 120,
                          child: _ChapterTitle(
                            asset: AdventureLevel.fromNumber(
                              chapter.firstLevel,
                            ).timerHudAsset,
                            title: chapter.title,
                            levels: '${chapter.firstLevel}–${chapter.lastLevel}',
                          ),
                        ),
                        Positioned(
                          right: 10,
                          top: 18,
                          child: Image.asset(
                            AdventureLevel.fromNumber(
                              chapter.firstLevel,
                            ).pauseButtonAsset,
                            width: 54,
                            height: 54,
                          ),
                        ),
                        Positioned(
                          left: 10,
                          bottom: 12,
                          child: _MapArrow(
                            asset: 'assets/images/left_arrow.png',
                            label: 'Previous ten levels',
                            enabled: _chapter > 0,
                            onTap: () => _changeChapter(-1),
                          ),
                        ),
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: _MapArrow(
                            asset: 'assets/images/right_arrow.png',
                            label: 'Next ten levels',
                            enabled: _chapter < 3,
                            onTap: () => _changeChapter(1),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _levelNode(int number, Offset position) {
    final unlocked = _controller.isUnlocked(number);
    final stars = _controller.starsFor(number);
    return Positioned(
      left: position.dx * 430 - 42,
      top: position.dy * 800 - 42,
      child: Semantics(
        button: unlocked,
        excludeSemantics: true,
        label: unlocked
            ? 'Adventure level $number, $stars stars'
            : 'Adventure level $number locked',
        child: InkWell(
          onTap: AudioService.tap(unlocked ? () => _openLevel(number) : null),
          borderRadius: BorderRadius.circular(44),
          child: SizedBox(
            width: 84,
            height: 84,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  bottom: 0,
                  child: unlocked
                      ? Container(
                      width: 65,
                      height: 65,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFFFFF4A8), Color(0xFFFFC84C)],
                        ),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF8A561A),
                          width: 3,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x77000000),
                            blurRadius: 4,
                            offset: Offset(2, 4),
                          ),
                        ],
                      ),
                        child: ImageNumber('$number', height: 46),
                      )
                      : Image.asset(
                          'assets/images/lock_level.png',
                          width: 65,
                          height: 65,
                          fit: BoxFit.contain,
                        ),
                ),
                Positioned(
                  top: 0,
                  child: Row(
                    children: List.generate(
                      3,
                      (index) => Image.asset(
                        index < stars
                            ? 'assets/images/game_star/star.png'
                            : 'assets/images/game_star/not_used_star.png',
                        width: 23,
                        height: 23,
                      ),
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
}

class _ChapterTitle extends StatelessWidget {
  const _ChapterTitle({
    required this.title,
    required this.levels,
    required this.asset,
  });

  final String title;
  final String levels;
  final String asset;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 70,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(asset, fit: BoxFit.fill),
        Padding(
          padding: const EdgeInsets.fromLTRB(36, 14, 36, 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFFA51512),
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'LEVELS $levels',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _MapArrow extends StatelessWidget {
  const _MapArrow({
    required this.asset,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final String asset;
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: enabled ? 1 : .35,
    child: Semantics(
      button: enabled,
      label: label,
      child: InkWell(
        onTap: AudioService.tap(enabled ? onTap : null),
        child: Image.asset(asset, width: 62, height: 72, fit: BoxFit.contain),
      ),
    ),
  );
}
