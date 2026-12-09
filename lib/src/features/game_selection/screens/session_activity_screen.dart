import 'package:flutter/material.dart';
import 'session_assessment_screen.dart';
import 'session_workshop_screen.dart';
import 'local_group_screen.dart';

enum SessionActivity { learn, explore, simulate, play }

class SessionActivityScreen extends StatelessWidget {
  const SessionActivityScreen({
    super.key,
    required this.sessionNumber,
    required this.activity,
  });
  final int sessionNumber;
  final SessionActivity activity;
  @override
  Widget build(BuildContext context) => activity == SessionActivity.play
      ? sessionNumber >= 7
            ? LocalGroupScreen(sessionNumber: sessionNumber)
            : SessionAssessmentScreen(sessionNumber: sessionNumber)
      : SessionWorkshopScreen(sessionNumber: sessionNumber, activity: activity);
}
