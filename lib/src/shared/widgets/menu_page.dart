import 'package:flutter/material.dart';
import 'game_button.dart';
import 'moving_background.dart';

/// The same raised gradient, white rim and background as the main menu.
class MenuPage extends StatelessWidget {
  const MenuPage({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      children: [
        const Positioned.fill(child: MovingBackground()),
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      shadows: [
                        Shadow(color: Colors.black45, offset: Offset(0, 3)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  ...children,
                  const SizedBox(height: 20),
                  MenuAction(
                    title: 'BACK',
                    icon: Icons.arrow_back_rounded,
                    color: const Color(0xFFFF9633),
                    onPressed: () => Navigator.maybePop(context),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class MenuAction extends StatelessWidget {
  const MenuAction({
    super.key,
    required this.title,
    required this.icon,
    required this.onPressed,
    this.color = const Color(0xFF3989EC),
  });
  final String title;
  final IconData icon;
  final VoidCallback? onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Center(
      child: GameMenuButton(
        title: title,
        icon: icon,
        topColor: Color.lerp(Colors.white, color, .55)!,
        bottomColor: color,
        onPressed: onPressed,
      ),
    ),
  );
}

class MenuPanel extends StatelessWidget {
  const MenuPanel({
    super.key,
    required this.child,
    this.color = const Color(0xFF3989EC),
  });
  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 22),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color.lerp(Colors.white, color, .08)!,
          Color.lerp(Colors.white, color, .24)!,
        ],
      ),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: [
        BoxShadow(
          color: color.withValues(alpha: .7),
          offset: const Offset(0, 6),
        ),
        const BoxShadow(
          color: Colors.black12,
          blurRadius: 12,
          offset: Offset(0, 10),
        ),
      ],
    ),
    child: DefaultTextStyle.merge(
      style: const TextStyle(color: Color(0xFF17354C), fontSize: 16),
      child: child,
    ),
  );
}
