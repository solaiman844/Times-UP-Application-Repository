import '../../core/services/audio_service.dart';
import 'package:flutter/material.dart';

class GameMenuButton extends StatefulWidget {
  final String title;
  final IconData icon;
  final Color topColor;
  final Color bottomColor;
  final VoidCallback? onPressed;

  const GameMenuButton({
    super.key,
    required this.title,
    required this.icon,
    required this.topColor,
    required this.bottomColor,
    required this.onPressed,
  });

  @override
  State<GameMenuButton> createState() => _GameMenuButtonState();
}

class _GameMenuButtonState extends State<GameMenuButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: widget.onPressed == null ? .55 : 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: SizedBox(
          width: double.infinity,
          height: 68,

          child: AnimatedScale(
            scale: _isPressed ? 0.96 : 1.0,
            duration: const Duration(milliseconds: 120),

            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),

              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),

                boxShadow: [
                  BoxShadow(
                    color: widget.bottomColor.withValues(alpha: 0.75),
                    offset: Offset(0, _isPressed ? 2 : 6),
                    blurRadius: 0,
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    offset: const Offset(0, 8),
                    blurRadius: 12,
                  ),
                ],
              ),

              child: Material(
                color: Colors.transparent,

                child: Ink(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),

                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [widget.topColor, widget.bottomColor],
                    ),

                    border: Border.all(color: Colors.white, width: 2),
                  ),

                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),

                    onHighlightChanged: (pressed) {
                      setState(() {
                        _isPressed = pressed;
                      });
                    },

                    onTap: AudioService.tap(widget.onPressed),

                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),

                      child: Row(
                        children: [
                          // BUTTON ICON
                          Container(
                            width: 42,
                            height: 42,

                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(13),
                            ),

                            child: Icon(
                              widget.icon,
                              color: Colors.white,
                              size: 27,
                            ),
                          ),

                          const SizedBox(width: 15),

                          // BUTTON TITLE
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                widget.title,
                                textAlign: TextAlign.center,

                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1,
                                  shadows: [
                                    Shadow(
                                      color: Colors.black26,
                                      offset: Offset(0, 2),
                                      blurRadius: 3,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(width: 42),
                        ],
                      ),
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
}
