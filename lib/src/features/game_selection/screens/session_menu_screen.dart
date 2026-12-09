import 'package:flutter/material.dart';
import '../../../core/services/storage_service.dart';
import '../../../shared/widgets/game_button.dart';
import '../../diagnostic/screens/session_diagnostic_screen.dart';
import '../models/session_curriculum.dart';
import 'session_activity_screen.dart';
import 'session_widgets.dart';

class SessionMenuScreen extends StatefulWidget {
  const SessionMenuScreen({super.key, required this.sessionNumber});
  final int sessionNumber;
  @override
  State<SessionMenuScreen> createState() => _SessionMenuScreenState();
}

class _SessionMenuScreenState extends State<SessionMenuScreen> {
  var _language = LessonLanguage.english;
  String t(String en, String fil) => translate(_language, en, fil);
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: LearningStore.instance,
    builder: (context, _) {
      final progress = LearningStore.instance.sessionProgressFor(
        widget.sessionNumber,
      );
      final topic = SessionCurriculum.topic(widget.sessionNumber);
      bool locked(int index) => !LearningStore.instance.sessionActivityUnlocked(
        widget.sessionNumber,
        index + 1,
      );
      return SessionShell(
        title: t(
          'SESSION ${widget.sessionNumber}',
          'SESYON ${widget.sessionNumber}',
        ),
        language: _language,
        onLanguageChanged: (value) => setState(() => _language = value),
        backNavigation: true,
        children: [
          LessonPanel(
            children: [
              Text(
                t(topic.en, topic.fil),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF17354C),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                t(
                  'PROGRESS • $progress of 5 completed',
                  'PAG-USAD • $progress sa 5 ang tapos',
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: progress / 5,
                minHeight: 12,
                borderRadius: BorderRadius.circular(8),
                color: const Color(0xFF22B774),
              ),
            ],
          ),
          for (var index = 0; index < 5; index++)
            Padding(
              padding: const EdgeInsets.only(bottom: 22),
              child: Semantics(
                enabled: !locked(index),
                label: locked(index) ? t('Locked', 'Naka-lock') : null,
                child: AbsorbPointer(
                  absorbing: locked(index),
                  child: Opacity(
                    opacity: locked(index) ? 0.55 : 1,
                    child: Center(
                      child: GameMenuButton(
                        title: t(
                          [
                            'DIAGNOSTIC',
                            'LEARN',
                            'EXPLORE',
                            'SIMULATE',
                            'PLAY',
                          ][index],
                          [
                            'PAGSUSULIT',
                            'MATUTO',
                            'TUKLASIN',
                            'SUBUKAN',
                            'MAGLARO',
                          ][index],
                        ),
                        icon: locked(index)
                            ? Icons.lock_rounded
                            : progress > index
                            ? Icons.check_circle_rounded
                            : [
                                Icons.fact_check_rounded,
                                Icons.school_rounded,
                                Icons.explore_rounded,
                                Icons.science_rounded,
                                Icons.sports_esports_rounded,
                              ][index],
                        topColor: const [
                          Color(0xFF7CCBFF),
                          Color(0xFF70E8A8),
                          Color(0xFFC3A8FF),
                          Color(0xFFFFCC55),
                          Color(0xFFFFA1C8),
                        ][index],
                        bottomColor: const [
                          Color(0xFF3989EC),
                          Color(0xFF22B774),
                          Color(0xFF7658D9),
                          Color(0xFFFF9633),
                          Color(0xFFE95E98),
                        ][index],
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => index == 0
                                ? SessionDiagnosticScreen(
                                    sessionNumber: widget.sessionNumber,
                                  )
                                : SessionActivityScreen(
                                    sessionNumber: widget.sessionNumber,
                                    activity: SessionActivity.values[index - 1],
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}
