import 'package:flutter/material.dart';

import '../../../core/services/audio_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../shared/widgets/moving_background.dart';
import '../../../shared/widgets/sculpted_math.dart';
import '../../home/screens/home_screen.dart';

/// First-launch setup kept intentionally short and readable for young learners.
class StudentIntroScreen extends StatefulWidget {
  const StudentIntroScreen({super.key});

  @override
  State<StudentIntroScreen> createState() => _StudentIntroScreenState();
}

class _StudentIntroScreenState extends State<StudentIntroScreen> {
  final _name = TextEditingController();
  String? _gender;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (_saving) return;
    final name = _name.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Please type your name first.');
      return;
    }
    if (_gender == null) {
      setState(() => _error = 'Please choose an option.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final store = LearningStore.instance;
      // A private stable ID keeps different students on a shared device apart.
      if (store.learner == 'Learner-1' && store.attempts.isEmpty) {
        await store.switchLearner('l${DateTime.now().microsecondsSinceEpoch}');
      }
      await store.saveStudentProfile(name: name, gender: _gender!);
      if (!mounted) return;
      await Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
    } catch (_) {
      if (mounted) setState(() => _error = 'Oops! Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF8DD5F6),
    body: Stack(
      children: [
        const Positioned.fill(child: MovingBackground()),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 56).clamp(
                    0,
                    double.infinity,
                  ),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Image.asset(
                              'assets/images/square_box/hi_pose_owl.png',
                              width: 96,
                              height: 110,
                              excludeFromSemantics: true,
                            ),
                            const SizedBox(width: 14),
                            const Flexible(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'TIMES UP!',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 34,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.6,
                                        shadows: [
                                          Shadow(
                                            color: Color(0xFF2464A4),
                                            offset: Offset(0, 3),
                                            blurRadius: 3,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: 5),
                                  Text(
                                    'Hello, math explorer!',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      shadows: [
                                        Shadow(
                                          color: Color(0xFF2464A4),
                                          blurRadius: 4,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 18,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color(0xFFB59AFF),
                                Color(0xFF9170ED),
                                Color(0xFF7658D9),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0xFF5238AA),
                                offset: Offset(0, 7),
                              ),
                            ],
                          ),
                          child: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'ENTER YOUR NAME',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 27,
                                fontWeight: FontWeight.w900,
                                letterSpacing: .8,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: const Color(0xFFFFC552),
                              width: 5,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0xFFC78A39),
                                offset: Offset(0, 8),
                              ),
                              BoxShadow(
                                color: Color(0x25235372),
                                blurRadius: 16,
                                offset: Offset(0, 12),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Let’s get ready to play!',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Color(0xFF17354C),
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 24),
                              const Text(
                                'YOUR NAME',
                                style: TextStyle(
                                  color: Color(0xFF7658D9),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1,
                                ),
                              ),
                              const SizedBox(height: 9),
                              TextField(
                                controller: _name,
                                enabled: !_saving,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.givenName],
                                autocorrect: false,
                                maxLength: 100,
                                style: const TextStyle(
                                  color: Color(0xFF17354C),
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Type your name',
                                  hintStyle: const TextStyle(
                                    color: Color(0xFF7E94AC),
                                    fontSize: 20,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  filled: true,
                                  fillColor: const Color(0xFFF0F8FF),
                                  counterText: '',
                                  helperText: 'Your first name or nickname',
                                  helperMaxLines: 2,
                                  helperStyle: const TextStyle(
                                    color: Color(0xFF526781),
                                    fontSize: 13,
                                  ),
                                  prefixIcon: const Icon(
                                    Icons.person_rounded,
                                    color: Color(0xFF7658D9),
                                    size: 28,
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 20,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(20),
                                    borderSide: const BorderSide(
                                      color: Color(0xFFD0E3F3),
                                      width: 2,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(20),
                                    borderSide: const BorderSide(
                                      color: Color(0xFFD0E3F3),
                                      width: 2,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(20),
                                    borderSide: const BorderSide(
                                      color: Color(0xFF9B7BFF),
                                      width: 3,
                                    ),
                                  ),
                                ),
                                onChanged: (_) => _error == null
                                    ? null
                                    : setState(() => _error = null),
                                onSubmitted: (_) => _continue(),
                              ),
                              const SizedBox(height: 24),
                              const Text(
                                'CHOOSE ONE',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Color(0xFF7658D9),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: _choice(
                                      'boy',
                                      'Boy',
                                      Icons.boy_rounded,
                                      const Color(0xFF3989EC),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _choice(
                                      'girl',
                                      'Girl',
                                      Icons.girl_rounded,
                                      const Color(0xFFE95E98),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _choice(
                                      'prefer_not_to_say',
                                      'Skip',
                                      Icons.star_rounded,
                                      const Color(0xFF9170ED),
                                    ),
                                  ),
                                ],
                              ),
                              if (_error != null) ...[
                                const SizedBox(height: 22),
                                Semantics(
                                  liveRegion: true,
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFEEF0),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      _error!,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Color(0xFFB32F48),
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 28),
                              GlossySubmitButton(
                                label: _saving ? 'SAVING...' : 'LET’S PLAY!',
                                onPressed: _saving ? null : _continue,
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
        ),
      ],
    ),
  );

  Widget _choice(String value, String label, IconData icon, Color color) {
    final selected = _gender == value;
    return Semantics(
      button: true,
      selected: selected,
      enabled: !_saving,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(color, Colors.white, .3)!,
              color,
              Color.lerp(color, Colors.black, .1)!,
            ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? const Color(0xFFFFC552) : Colors.white,
            width: 3,
          ),
          boxShadow: [
            BoxShadow(
              color: Color.lerp(color, Colors.black, .25)!,
              offset: Offset(0, selected ? 3 : 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(15),
            onTap: AudioService.tap(
              _saving
                  ? null
                  : () => setState(() {
                      _gender = value;
                      _error = null;
                    }),
            ),
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 6,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(child: Icon(icon, color: Colors.white, size: 38)),
                      const SizedBox(height: 5),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  const Positioned(
                    top: 5,
                    right: 5,
                    child: Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFFFFF0AD),
                      size: 19,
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
