import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/audio_service.dart';
import '../../../shared/widgets/moving_background.dart';
import '../../../shared/widgets/sculpted_math.dart';
import '../models/session_curriculum.dart';
import '../models/hint_solution.dart';
import 'session_hint_scene.dart';

enum LessonLanguage { english, filipino, bilingual }

enum SessionPauseAction { mainMenu, restart }

typedef MultiplicationTableResult = ({int table, Set<int> discovered});

String sessionMenuRouteName(int sessionNumber) => '/session/$sessionNumber';

/// Explicit completion navigation bypasses the system-back pause action.
void goBackToSession(BuildContext context, int sessionNumber) {
  Navigator.of(context).popUntil(
    (route) =>
        route.settings.name == sessionMenuRouteName(sessionNumber) ||
        route.isFirst,
  );
}

String translate(LessonLanguage language, String en, String fil) =>
    switch (language) {
      LessonLanguage.english => en,
      LessonLanguage.filipino => fil,
      LessonLanguage.bilingual => '$en\n$fil',
    };

class SessionShell extends StatelessWidget {
  const SessionShell({
    super.key,
    required this.title,
    required this.language,
    required this.onLanguageChanged,
    required this.children,
    this.onLeaving,
    this.onRestart,
    this.pauseTitle,
    this.backNavigation = false,
    this.showTitle = true,
    this.referenceAmber = false,
    this.headerBuilder,
    this.fixedChild,
    this.hideLanguage = false,
  });
  final String title;
  final LessonLanguage language;
  final ValueChanged<LessonLanguage> onLanguageChanged;
  final List<Widget> children;
  final Future<void> Function()? onLeaving;
  final Future<void> Function()? onRestart;
  final String? pauseTitle;
  final bool backNavigation;
  final bool showTitle;
  final bool referenceAmber;
  final Widget Function(VoidCallback openMenu)? headerBuilder;
  final Widget? fixedChild;
  final bool hideLanguage;

  void _back(BuildContext context) {
    final save = onLeaving?.call();
    _exitCurrentRoute(context);
    if (save != null) unawaited(save);
  }

  void _exitCurrentRoute(BuildContext context) {
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    if (route != null && !route.isFirst) {
      navigator.removeRoute(route);
    } else {
      navigator.maybePop();
    }
  }

  Future<void> _pause(BuildContext context) async {
    await AudioService.pauseMusic();
    if (!context.mounted) return;
    final action = await showSessionPauseHud(
      context,
      title: pauseTitle ?? title,
      language: language,
      canRestart: onRestart != null,
    );
    if (!context.mounted) return;
    await AudioService.resumeMusic();
    if (!context.mounted) return;
    if (action == SessionPauseAction.mainMenu) {
      final save = onLeaving?.call();
      if (context.mounted) _exitCurrentRoute(context);
      if (save != null) unawaited(save);
    } else if (action == SessionPauseAction.restart && onRestart != null) {
      await onRestart!();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _pause(context);
    },
    child: Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: MovingBackground()),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
                  child:
                      headerBuilder?.call(() => _pause(context)) ??
                      Row(
                        children: [
                          SessionReferenceButton(
                            label: backNavigation
                                ? translate(language, 'BACK', 'BUMALIK')
                                : translate(language, 'MENU', 'MENU'),
                            width: 120,
                            color: backNavigation
                                ? const Color(0xFFEE6262)
                                : referenceAmber
                                ? const Color(0xFFFFC552)
                                : const Color(0xFFEE6262),
                            onPressed: () => backNavigation
                                ? _back(context)
                                : _pause(context),
                          ),
                          const Spacer(),
                          if (!hideLanguage)
                            Container(
                              width: 120,
                              constraints: const BoxConstraints(minHeight: 60),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                gradient: _buttonGradient(
                                  referenceAmber
                                      ? const Color(0xFFFFC552)
                                      : const Color(0xFF7658D9),
                                ),
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: Colors.white,
                                  width: 3,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: referenceAmber
                                        ? const Color(0xFFC78A39)
                                        : const Color(0xFF5238AA),
                                    offset: const Offset(0, 7),
                                  ),
                                ],
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<LessonLanguage>(
                                  value: language,
                                  isExpanded: true,
                                  dropdownColor: referenceAmber
                                      ? const Color(0xFFFFC552)
                                      : const Color(0xFF7658D9),
                                  iconEnabledColor: Colors.white,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                  ),
                                  selectedItemBuilder: (_) => const [
                                    Center(child: Text('ENG')),
                                    Center(child: Text('FIL')),
                                    Center(child: Text('BOTH')),
                                  ],
                                  onChanged: (value) {
                                    if (value != null) onLanguageChanged(value);
                                  },
                                  items: const [
                                    DropdownMenuItem(
                                      value: LessonLanguage.english,
                                      child: Text('English'),
                                    ),
                                    DropdownMenuItem(
                                      value: LessonLanguage.filipino,
                                      child: Text('Filipino'),
                                    ),
                                    DropdownMenuItem(
                                      value: LessonLanguage.bilingual,
                                      child: Text('Bilingual'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                ),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: fixedChild != null
                          ? Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                              child: fixedChild!,
                            )
                          : ListView(
                              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                              children: [
                                if (showTitle) ...[
                                  Text(
                                    title,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 28,
                                      fontWeight: FontWeight.w900,
                                      shadows: [
                                        Shadow(
                                          color: Colors.black45,
                                          offset: Offset(0, 3),
                                          blurRadius: 5,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                ],
                                ...children,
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
    ),
  );
}

class LessonPanel extends StatelessWidget {
  const LessonPanel({super.key, required this.children, this.amber = false});
  final List<Widget> children;
  final bool amber;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 18),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      gradient: amber
          ? null
          : const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFF0FCFF), Color(0xFFD7F3FF)],
            ),
      color: amber ? Colors.white : null,
      borderRadius: BorderRadius.circular(26),
      border: Border.all(
        color: amber ? const Color(0xFFFFC552) : Colors.white,
        width: amber ? 5 : 3,
      ),
      boxShadow: [
        BoxShadow(
          color: amber ? const Color(0xFFC78A39) : const Color(0x552369A8),
          offset: const Offset(0, 7),
          blurRadius: 0,
        ),
      ],
    ),
    child: DefaultTextStyle.merge(
      style: const TextStyle(color: Color(0xFF17354C), height: 1.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

class LessonAction extends StatelessWidget {
  const LessonAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon = Icons.arrow_forward_rounded,
    this.orange = false,
    this.color,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData icon;
  final bool orange;
  final Color? color;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 10),
    child: Center(
      child: SessionReferenceButton(
        label: label,
        icon: icon,
        color: color ?? _lessonActionColor(label, orange),
        onPressed: onPressed,
      ),
    ),
  );
}

Color _lessonActionColor(String label, bool orange) {
  final value = label.toUpperCase();
  if (value.contains('MAIN MENU') ||
      value.contains('BACK TO') ||
      value.contains('EXIT') ||
      value.contains('BUMALIK') ||
      value.contains('SA SESYON')) {
    return const Color(0xFFEE6262);
  }
  if (value.contains('HINT') || value.contains('PAHIWATIG')) {
    return const Color(0xFF9B7BFF);
  }
  if (value.contains('CHECK') ||
      value.contains('SUBMIT') ||
      value.contains('FINISH') ||
      value.contains('START') ||
      value.contains('SURIIN') ||
      value.contains('ISUMITE') ||
      value.contains('TAPUSIN') ||
      value.contains('SIMULAN')) {
    return const Color(0xFF39B87C);
  }
  if (value.contains('LISTEN') ||
      value.contains('TABLE') ||
      value.contains('PAKINGGAN') ||
      value.contains('TALAAN')) {
    return const Color(0xFF5A9FE8);
  }
  if (orange ||
      value.contains('PREVIOUS') ||
      value.contains('TRY AGAIN') ||
      value.contains('NAUNA') ||
      value.contains('SUBUKAN MULI')) {
    return const Color(0xFFFF9633);
  }
  return const Color(0xFF7658D9);
}

class SessionReferenceButton extends StatelessWidget {
  const SessionReferenceButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.width,
    this.color = const Color(0xFFFFC552),
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double? width;
  final Color color;
  Widget get _label => Text(
    label,
    textAlign: TextAlign.center,
    style: const TextStyle(
      color: Colors.white,
      fontSize: 17,
      fontWeight: FontWeight.w900,
    ),
  );

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: onPressed == null ? .45 : 1,
    child: Container(
      width: width,
      constraints: const BoxConstraints(minHeight: 60),
      decoration: BoxDecoration(
        gradient: _buttonGradient(color),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: [
          BoxShadow(
            color: Color.lerp(color, Colors.black, .24)!,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: AudioService.tap(onPressed),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: icon == null ? 6 : 14,
              vertical: 12,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: width == null ? MainAxisSize.max : MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, color: Colors.white),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: label.length <= 7 && !label.contains('\n')
                      ? FittedBox(fit: BoxFit.scaleDown, child: _label)
                      : _label,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

LinearGradient _buttonGradient(Color color) => LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [
    Color.lerp(color, Colors.white, .24)!,
    color,
    Color.lerp(color, Colors.black, .10)!,
  ],
  stops: const [0, .58, 1],
);

Future<SessionPauseAction?> showSessionPauseHud(
  BuildContext context, {
  required String title,
  required LessonLanguage language,
  bool canRestart = true,
}) => showDialog<SessionPauseAction>(
  context: context,
  barrierDismissible: false,
  barrierColor: const Color(0xAA244953),
  builder: (_) => _SessionPauseHud(
    title: title,
    language: language,
    canRestart: canRestart,
  ),
);

Future<void> showSessionHintHud(
  BuildContext context, {
  required String hint,
  required LessonLanguage language,
  HintSolution? solution,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  barrierColor: const Color(0xAA244953),
  builder: (dialogContext) =>
      _SessionHintHud(hint: hint, language: language, solution: solution),
);

class _SessionHintHud extends StatefulWidget {
  const _SessionHintHud({
    required this.hint,
    required this.language,
    this.solution,
  });
  final String hint;
  final LessonLanguage language;
  final HintSolution? solution;
  @override
  State<_SessionHintHud> createState() => _SessionHintHudState();
}

class _SessionHintHudState extends State<_SessionHintHud>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  Timer? _timer;
  final _contentScroll = ScrollController();
  int _index = 0;
  bool _playing = true;
  bool _started = false;
  List<HintStep> get steps => widget.solution?.steps ?? const [];
  String t(String en, String fil) => translate(widget.language, en, fil);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _playing = false;
      _animation.value = 1;
    } else if (steps.isNotEmpty) {
      _animation.forward();
      _schedule();
    }
  }

  void _schedule() {
    _timer?.cancel();
    if (!_playing || _index >= steps.length - 1) return;
    _timer = Timer(const Duration(milliseconds: 3200), () {
      if (!mounted) return;
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (ModalRoute.of(context)?.isCurrent != true ||
          lifecycle != null && lifecycle != AppLifecycleState.resumed) {
        _schedule();
        return;
      }
      _showStep(_index + 1);
    });
  }

  void _showStep(int index, {bool manual = false}) {
    _timer?.cancel();
    setState(() {
      _index = index.clamp(0, steps.length - 1);
      if (manual || _index == steps.length - 1) _playing = false;
    });
    if (_contentScroll.hasClients) _contentScroll.jumpTo(0);
    if (MediaQuery.disableAnimationsOf(context)) {
      _animation.value = 1;
    } else {
      _animation.forward(from: 0);
    }
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _animation.dispose();
    _contentScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _ModalTitle(title: 'HINT'),
          Flexible(
            child: SingleChildScrollView(
              controller: _contentScroll,
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 260),
                padding: const EdgeInsets.all(8),
                decoration: _referenceDecoration(),
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(minHeight: 238),
                  padding: const EdgeInsets.all(16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (steps.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Text(
                          t(
                            'STEP ${_index + 1} OF ${steps.length}',
                            'HAKBANG ${_index + 1} SA ${steps.length}',
                          ),
                          style: const TextStyle(
                            color: Color(0xFF7658D9),
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: (_index + 1) / steps.length,
                          color: const Color(0xFF9B7BFF),
                          backgroundColor: const Color(0xFFEDE7FA),
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        const SizedBox(height: 16),
                        SessionHintScene(
                          key: ValueKey(_index),
                          step: steps[_index],
                          animation: _animation,
                          representation: widget.solution!.representation,
                        ),
                        const SizedBox(height: 16),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: Text(
                            t(
                              steps[_index].description.en,
                              steps[_index].description.fil,
                            ),
                            key: ValueKey('hint-description-$_index'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.black,
                              fontSize: 17,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                      if (steps.isNotEmpty) const Divider(height: 26),
                      Text(
                        widget.hint,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (steps.isNotEmpty) ...[
            Row(
              children: [
                Expanded(
                  child: SessionReferenceButton(
                    label: t('PREV STEP', 'NAUNA'),
                    color: const Color(0xFF08AFE3),
                    onPressed: _index > 0
                        ? () => _showStep(_index - 1, manual: true)
                        : null,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SessionReferenceButton(
                    label: _index == steps.length - 1
                        ? t('REPLAY', 'ULITIN')
                        : _playing
                        ? t('PAUSE', 'IHINTO')
                        : t('PLAY', 'ITULOY'),
                    color: const Color(0xFF9B7BFF),
                    onPressed: () {
                      if (_index == steps.length - 1) {
                        _playing = true;
                        _showStep(0);
                      } else {
                        setState(() => _playing = !_playing);
                        if (_playing) {
                          if (!MediaQuery.disableAnimationsOf(context)) {
                            _animation.forward();
                          }
                          _schedule();
                        } else {
                          _timer?.cancel();
                          _animation.stop();
                        }
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SessionReferenceButton(
                    label: t('NEXT STEP', 'SUNOD'),
                    color: const Color(0xFF39B87C),
                    onPressed: _index < steps.length - 1
                        ? () => _showStep(_index + 1, manual: true)
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],
          SizedBox(
            width: double.infinity,
            child: SessionReferenceButton(
              label: t('BACK', 'BUMALIK'),
              color: const Color(0xFFEE6262),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<MultiplicationTableResult?> showMultiplicationTableHud(
  BuildContext context, {
  required LessonLanguage language,
  int initialTable = 1,
  Set<int> discoveredTables = const <int>{},
}) => showDialog<MultiplicationTableResult>(
  context: context,
  barrierDismissible: false,
  barrierColor: const Color(0xAA244953),
  builder: (_) => _MultiplicationTableHud(
    language: language,
    initialTable: initialTable,
    discoveredTables: discoveredTables,
  ),
);

class _SessionPauseHud extends StatefulWidget {
  const _SessionPauseHud({
    required this.title,
    required this.language,
    required this.canRestart,
  });
  final String title;
  final LessonLanguage language;
  final bool canRestart;

  @override
  State<_SessionPauseHud> createState() => _SessionPauseHudState();
}

class _SessionPauseHudState extends State<_SessionPauseHud> {
  bool sound = true;
  bool voice = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (!mounted) return;
      setState(() {
        sound = prefs.getBool('soundEffects') ?? true;
        voice = prefs.getBool('voiceEnabled') ?? false;
      });
    });
  }

  Future<void> _toggle(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
    if (mounted) {
      setState(() => key == 'soundEffects' ? sound = value : voice = value);
    }
  }

  @override
  Widget build(BuildContext context) => _SessionModal(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ModalTitle(title: widget.title.toUpperCase()),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
          decoration: _referenceDecoration(),
          child: Column(
            children: [
              Text(
                translate(widget.language, 'PAUSE', 'NAKA-PAUSE'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 38,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 16),
              SessionReferenceButton(
                label: translate(
                  widget.language,
                  'BACK TO SESSION',
                  'BUMALIK SA SESYON',
                ),
                color: const Color(0xFFEE6262),
                onPressed: () =>
                    Navigator.pop(context, SessionPauseAction.mainMenu),
              ),
              const SizedBox(height: 12),
              SessionReferenceButton(
                label: translate(widget.language, 'RESTART', 'ULITIN'),
                color: const Color(0xFFFF9633),
                onPressed: widget.canRestart
                    ? () => Navigator.pop(context, SessionPauseAction.restart)
                    : null,
              ),
              const SizedBox(height: 12),
              SessionReferenceButton(
                label:
                    '${translate(widget.language, 'SOUND EFFECT', 'TUNOG')}: ${sound ? 'ON' : 'OFF'}',
                color: const Color(0xFFA58AEF),
                onPressed: () => _toggle('soundEffects', !sound),
              ),
              const SizedBox(height: 12),
              SessionReferenceButton(
                label:
                    '${translate(widget.language, 'VOICE PROMPT', 'GABAY NA BOSES')}: ${voice ? 'ON' : 'OFF'}',
                color: const Color(0xFF08AFE3),
                onPressed: () => _toggle('voiceEnabled', !voice),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        SizedBox(
          width: double.infinity,
          child: SessionReferenceButton(
            label: translate(widget.language, 'CONTINUE', 'MAGPATULOY'),
            color: const Color(0xFF39B87C),
            onPressed: () => Navigator.pop(context),
          ),
        ),
      ],
    ),
  );
}

class _MultiplicationTableHud extends StatefulWidget {
  const _MultiplicationTableHud({
    required this.language,
    required this.initialTable,
    required this.discoveredTables,
  });
  final LessonLanguage language;
  final int initialTable;
  final Set<int> discoveredTables;

  @override
  State<_MultiplicationTableHud> createState() =>
      _MultiplicationTableHudState();
}

class _MultiplicationTableHudState extends State<_MultiplicationTableHud> {
  late int table;
  late Set<int> discovered;

  @override
  void initState() {
    super.initState();
    table = widget.initialTable.clamp(1, 12);
    discovered = Set<int>.from(widget.discoveredTables)..add(table);
  }

  void _select(int value) => setState(() {
    table = value;
    discovered.add(value);
  });

  @override
  Widget build(BuildContext context) => _SessionModal(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: _referenceDecoration(),
          child: LayoutBuilder(
            builder: (context, constraints) => GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: constraints.maxWidth < 400 ? 3 : 6,
              mainAxisSpacing: 9,
              crossAxisSpacing: 9,
              childAspectRatio: 1.05,
              children: [
                for (var number = 1; number <= 12; number++)
                  SessionReferenceButton(
                    label: '$number',
                    color: discovered.contains(number)
                        ? const Color(0xFF52D39A)
                        : const Color(0xFFFFC552),
                    onPressed: () => _select(number),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        const _ModalTitle(title: 'TABLE'),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: _referenceDecoration(),
          child: Column(
            children: [
              for (var row = 1; row <= 6; row++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(
                        child: _TableFact(a: table, b: row),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _TableFact(a: table, b: row + 6),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: SessionReferenceButton(
                label: translate(widget.language, 'PREV', 'NAUNA'),
                color: const Color(0xFFFF9633),
                onPressed: () => _select(table == 1 ? 12 : table - 1),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 78,
              child: SessionReferenceButton(label: '$table', onPressed: null),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SessionReferenceButton(
                label: translate(widget.language, 'NEXT', 'SUNOD'),
                color: const Color(0xFF5A9FE8),
                onPressed: () => _select(table == 12 ? 1 : table + 1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: SessionReferenceButton(
            label: translate(widget.language, 'BACK', 'BUMALIK'),
            color: const Color(0xFFEE6262),
            onPressed: () =>
                Navigator.pop(context, (table: table, discovered: discovered)),
          ),
        ),
      ],
    ),
  );
}

class _TableFact extends StatelessWidget {
  const _TableFact({required this.a, required this.b});
  final int a;
  final int b;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          decoration: _smallReferenceDecoration(),
          child: Text(
            '$a × $b',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
      const SizedBox(width: 6),
      Container(
        width: 50,
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
        decoration: _smallReferenceDecoration(),
        child: Text(
          '${a * b}',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    ],
  );
}

class _SessionModal extends StatelessWidget {
  const _SessionModal({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
    backgroundColor: Colors.transparent,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: SingleChildScrollView(child: child),
    ),
  );
}

class _ModalTitle extends StatelessWidget {
  const _ModalTitle({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
    decoration: _referenceDecoration(),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        title,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 54,
          fontWeight: FontWeight.w900,
        ),
      ),
    ),
  );
}

BoxDecoration _referenceDecoration() => BoxDecoration(
  color: const Color(0xFFFFC552),
  borderRadius: BorderRadius.circular(20),
  border: Border.all(color: Colors.white, width: 3),
  boxShadow: const [BoxShadow(color: Color(0xFFC98242), offset: Offset(0, 7))],
);

BoxDecoration _smallReferenceDecoration() => BoxDecoration(
  color: const Color(0xFFFFC552),
  borderRadius: BorderRadius.circular(11),
  border: Border.all(color: Colors.white, width: 2),
  boxShadow: const [BoxShadow(color: Color(0xFFC98242), offset: Offset(0, 5))],
);

class ProductDisplay extends StatelessWidget {
  const ProductDisplay({
    super.key,
    required this.item,
    this.reveal = false,
    this.vertical = true,
  });
  final SessionItem item;
  final bool reveal;
  final bool vertical;
  @override
  Widget build(BuildContext context) {
    if (item.a == null) return const SizedBox.shrink();
    final a = item.masked ?? '${item.a}';
    final answer = item.masked != null || reveal ? '${item.a! * item.b!}' : '?';
    const blue = [Color(0xFF27EDFF), Color(0xFF00BBFF), Color(0xFF0755E7)];
    const orange = [Color(0xFFFFEB3C), Color(0xFFFF9900), Color(0xFFF04400)];
    const purple = [Color(0xFFF18AFF), Color(0xFFCE09F4), Color(0xFF8304CA)];
    const navy = [Color(0xFF4977BA), Color(0xFF2D5794), Color(0xFF1A3563)];
    final columns = [
      a.length,
      '${item.b}'.length + 2,
      answer.length,
    ].reduce((first, second) => first > second ? first : second);
    return Semantics(
      label: '$a times ${item.b} equals $answer',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: vertical
                  ? SizedBox(
                      width: columns * 44.0 + 12,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          SculptedMathText(a, colors: blue, height: 64),
                          SculptedMathText(
                            '× ${item.b}',
                            colors: orange,
                            height: 64,
                          ),
                          const Divider(
                            height: 16,
                            thickness: 3,
                            color: Color(0xFFB9C9DD),
                          ),
                          SculptedMathText(answer, colors: purple, height: 64),
                        ],
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SculptedMathText(a, colors: blue, height: 104),
                        const SizedBox(width: 4),
                        const SculptedMathText('×', colors: navy, height: 64),
                        const SizedBox(width: 4),
                        SculptedMathText(
                          '${item.b}',
                          colors: orange,
                          height: 104,
                        ),
                        const SizedBox(width: 4),
                        const SculptedMathText('=', colors: navy, height: 64),
                        const SizedBox(width: 4),
                        SculptedMathText(answer, colors: purple, height: 104),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lattice boxes use a bottom-left to top-right diagonal.
class LatticeGrid extends StatelessWidget {
  const LatticeGrid({
    super.key,
    required this.a,
    required this.b,
    this.reveal = false,
  });
  final int a;
  final int b;
  final bool reveal;
  @override
  Widget build(BuildContext context) {
    final top = '$a'.split('').map(int.parse).toList();
    final side = '$b'.split('').map(int.parse).toList();
    return Column(
      children: [
        Row(
          children: [
            for (final digit in top)
              Expanded(
                child: Center(
                  child: Text(
                    '$digit',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            const SizedBox(width: 26),
          ],
        ),
        for (final digit in side)
          Row(
            children: [
              for (final other in top)
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF0BF),
                        border: Border.all(color: const Color(0xFFB48525)),
                      ),
                      child: CustomPaint(
                        painter: _Diagonal(),
                        child: Stack(
                          children: [
                            Align(
                              alignment: const Alignment(-.6, -.6),
                              child: Text(
                                reveal ? '${digit * other ~/ 10}' : '?',
                                style: const TextStyle(fontSize: 22),
                              ),
                            ),
                            Align(
                              alignment: const Alignment(.6, .6),
                              child: Text(
                                reveal ? '${digit * other % 10}' : '?',
                                style: const TextStyle(fontSize: 22),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              SizedBox(
                width: 26,
                child: Text(
                  '$digit',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _Diagonal extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) => canvas.drawLine(
    Offset(0, size.height),
    Offset(size.width, 0),
    Paint()
      ..color = const Color(0xFFB48525)
      ..strokeWidth = 1.5,
  );
  @override
  bool shouldRepaint(_Diagonal oldDelegate) => false;
}
