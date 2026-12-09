import 'package:flutter/material.dart';

import '../../../core/services/audio_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../shared/widgets/moving_background.dart';
import '../models/session_curriculum.dart';
import 'session_menu_screen.dart';
import 'session_widgets.dart';

class GameSelectionScreen extends StatelessWidget {
  const GameSelectionScreen({super.key, this.onMusicChanged});

  final ValueChanged<bool>? onMusicChanged;

  static const _gameColors = <(Color, Color)>[
    (Color(0xFF63B6FF), Color(0xFF3279E6)),
    (Color(0xFFB69AFF), Color(0xFF7454D6)),
    (Color(0xFF70E8A8), Color(0xFF22B774)),
    (Color(0xFFFFCC55), Color(0xFFFF9633)),
    (Color(0xFFFFA1C8), Color(0xFFE95E98)),
    (Color(0xFF71E4EC), Color(0xFF20AAB7)),
    (Color(0xFFFFA1A1), Color(0xFFEE6262)),
    (Color(0xFFFFE382), Color(0xFFE6AF32)),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF8DD5F6),
    body: Stack(
      fit: StackFit.expand,
      children: [
        const MovingBackground(),
        Container(color: const Color(0x0DFFFFFF)),
        SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SessionReferenceButton(
                    label: 'BACK',
                    width: 120,
                    color: const Color(0xFFEE6262),
                    onPressed: () => Navigator.maybePop(context),
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 430),
                    child: Column(
                      children: [
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 16,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color(0xFFA58AFF),
                                Color(0xFF7658D9),
                                Color(0xFF6245BB),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0xFF5238AA),
                                offset: Offset(0, 6),
                              ),
                            ],
                          ),
                          child: const Text(
                            'Choose your session',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        Expanded(
                          child: ListenableBuilder(
                            listenable: LearningStore.instance,
                            builder: (context, _) => ListView.separated(
                              padding: const EdgeInsets.fromLTRB(
                                24,
                                16,
                                24,
                                32,
                              ),
                              itemCount: _gameColors.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 20),
                              itemBuilder: (context, index) {
                                final colors = _gameColors[index];
                                final session = SessionCurriculum.order[index];
                                final locked =
                                    !LearningStore.instance.reviewModeEnabled &&
                                    index > 0 &&
                                    LearningStore.instance.sessionProgressFor(
                                          SessionCurriculum.order[index - 1],
                                        ) <
                                        5;
                                return _SessionGameButton(
                                  sessionNumber: session,
                                  locked: locked,
                                  topColor: colors.$1,
                                  bottomColor: colors.$2,
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      settings: RouteSettings(
                                        name: sessionMenuRouteName(session),
                                      ),
                                      builder: (_) => SessionMenuScreen(
                                        sessionNumber: session,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _SessionGameButton extends StatefulWidget {
  const _SessionGameButton({
    required this.sessionNumber,
    required this.topColor,
    required this.bottomColor,
    required this.onPressed,
    this.locked = false,
  });

  final int sessionNumber;
  final Color topColor;
  final Color bottomColor;
  final VoidCallback onPressed;
  final bool locked;

  @override
  State<_SessionGameButton> createState() => _SessionGameButtonState();
}

class _SessionGameButtonState extends State<_SessionGameButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Session ${widget.sessionNumber}',
    child: GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.locked ? null : AudioService.tap(widget.onPressed),
      child: AnimatedScale(
        scale: _isPressed ? .97 : 1,
        duration: const Duration(milliseconds: 120),
        child: Container(
          height: 285,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [widget.topColor, widget.bottomColor],
            ),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(
                color: widget.bottomColor.withValues(alpha: .75),
                offset: Offset(0, _isPressed ? 3 : 8),
                blurRadius: 0,
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(27),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Expanded(
                    child: Image.asset(
                      'assets/images/session/session ${widget.sessionNumber}.png',
                      width: double.infinity,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                  ),
                  Container(
                    height: 82,
                    width: double.infinity,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .35),
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(27),
                      ),
                      border: Border(
                        top: BorderSide(
                          color: Colors.white.withValues(alpha: .8),
                          width: 2,
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (widget.locked)
                          const Padding(
                            padding: EdgeInsets.only(right: 8),
                            child: Icon(
                              Icons.lock_rounded,
                              color: Colors.white,
                            ),
                          ),
                        Text(
                          'SESSION ${widget.sessionNumber}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.2,
                            shadows: [
                              Shadow(
                                color: Colors.black26,
                                offset: Offset(0, 2),
                                blurRadius: 3,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
