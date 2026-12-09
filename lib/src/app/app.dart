import '../core/services/audio_service.dart';
import 'package:flutter/material.dart';
import '../core/services/storage_service.dart';
import '../core/services/graphics_settings.dart';
import '../core/services/sync_service.dart';
import '../features/home/screens/home_screen.dart';
import '../features/intro/screens/student_intro_screen.dart';

class MathLabApp extends StatefulWidget {
  const MathLabApp({super.key});
  @override
  State<MathLabApp> createState() => _MathLabAppState();
}

class _MathLabAppState extends State<MathLabApp> {
  late Future<void> loading = _initialize();

  Future<void> _initialize() async {
    await LearningStore.instance.initialize();
    await GraphicsSettings.initialize();
    await SyncService.instance.initialize();
  }

  @override
  void dispose() {
    AudioService.dispose();
    SyncService.instance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Times UP',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
      scaffoldBackgroundColor: Colors.white,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 52)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 52)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
    ),
    home: FutureBuilder<void>(
      future: loading,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Could not load local progress. Please try again.',
                  ),
                  FilledButton(
                    onPressed: AudioService.tap(
                      () => setState(() => loading = _initialize()),
                    ),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return LearningStore.instance.studentName.trim().isEmpty
            ? const StudentIntroScreen()
            : const HomeScreen();
      },
    ),
  );
}
