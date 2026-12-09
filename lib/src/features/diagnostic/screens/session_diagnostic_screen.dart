import 'package:flutter/material.dart';
import '../../game_selection/screens/session_assessment_screen.dart';

class SessionDiagnosticScreen extends StatelessWidget {
  const SessionDiagnosticScreen({super.key, required this.sessionNumber});
  final int sessionNumber;
  @override
  Widget build(BuildContext context) =>
      SessionAssessmentScreen(sessionNumber: sessionNumber, diagnostic: true);
}
