import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../shared/widgets/menu_page.dart';
import 'screens/desktop_dashboard_screen.dart';

class TeacherDesktopApp extends StatefulWidget {
  const TeacherDesktopApp({super.key});
  @override
  State<TeacherDesktopApp> createState() => _TeacherDesktopAppState();
}

class _TeacherDesktopAppState extends State<TeacherDesktopApp> {
  late Future<String> _loading = _initialize();
  Future<String> _initialize() async {
    final config = Map<String, dynamic>.from(
      jsonDecode(await rootBundle.loadString('config/supabase.public.json'))
          as Map,
    );
    const overrideUrl = String.fromEnvironment('SUPABASE_URL');
    const overrideKey = String.fromEnvironment('SUPABASE_ANON_KEY');
    if (overrideUrl.isEmpty != overrideKey.isEmpty) {
      throw StateError(
        'Override both SUPABASE_URL and SUPABASE_ANON_KEY together.',
      );
    }
    final url = overrideUrl.isNotEmpty
        ? overrideUrl
        : '${config['SUPABASE_URL'] ?? ''}';
    final key = overrideKey.isNotEmpty
        ? overrideKey
        : '${config['SUPABASE_ANON_KEY'] ?? ''}';
    if (Uri.tryParse(url)?.scheme != 'https' ||
        key.isEmpty ||
        key.startsWith('sb_secret_')) {
      throw StateError(
        'Configure a Supabase HTTPS URL and publishable client key.',
      );
    }
    if (key.split('.').length == 3) {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(key.split('.')[1]))),
      );
      if (payload['role'] != 'anon') {
        throw StateError(
          'Use a publishable/anon key, never a service-role key.',
        );
      }
    }
    await Supabase.initialize(
      url: url,
      publishableKey: key,
      authOptions: FlutterAuthClientOptions(
        detectSessionInUri: false,
        localStorage: SharedPreferencesLocalStorage(
          persistSessionKey: 'mathlab-teacher-auth:${Uri.parse(url).host}',
        ),
      ),
    );
    return url;
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Times UP Teacher',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3989EC)),
      scaffoldBackgroundColor: const Color(0xFFEDF6FE),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    home: FutureBuilder<String>(
      future: _loading,
      builder: (context, result) {
        if (result.hasError) {
          return Scaffold(
            body: Center(
              child: SizedBox(
                width: 480,
                child: MenuPanel(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.cloud_off_rounded, size: 60),
                      const Text('Teacher app could not start.'),
                      Text('${result.error}'),
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: () =>
                            setState(() => _loading = _initialize()),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }
        if (!result.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return _TeacherGate(project: result.data!);
      },
    ),
  );
}

class _TeacherGate extends StatelessWidget {
  const _TeacherGate({required this.project});
  final String project;
  @override
  Widget build(BuildContext context) => StreamBuilder<AuthState>(
    stream: Supabase.instance.client.auth.onAuthStateChange,
    builder: (context, _) {
      final user = Supabase.instance.client.auth.currentUser;
      return user == null
          ? _TeacherLogin(project: project)
          : DesktopDashboardScreen(
              key: ValueKey(user.id),
              client: Supabase.instance.client,
              project: project,
              teacherId: user.id,
              email: user.email ?? 'Teacher',
            );
    },
  );
}

class _TeacherLogin extends StatefulWidget {
  const _TeacherLogin({required this.project});
  final String project;
  @override
  State<_TeacherLogin> createState() => _TeacherLoginState();
}

class _TeacherLoginState extends State<_TeacherLogin> {
  final _email = TextEditingController(), _password = TextEditingController();
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_email.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() => _error = 'Enter your teacher email and password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.auth
          .signInWithPassword(
            email: _email.text.trim(),
            password: _password.text,
          )
          .timeout(const Duration(seconds: 30));
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not sign in. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/images/backgrounds/back.png',
            fit: BoxFit.cover,
          ),
        ),
        const Positioned.fill(child: ColoredBox(color: Color(0x554484BA))),
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 470),
              child: MenuPanel(
                child: Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.asset(
                        'assets/images/app-icon.png',
                        width: 88,
                        height: 88,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const Text(
                      'TIMES UP! TEACHER',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 29,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const Text(
                      'Your classroom, together.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 26),
                    TextField(
                      controller: _email,
                      enabled: !_busy,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Teacher email',
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _password,
                      enabled: !_busy,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'Password'),
                      onSubmitted: (_) {
                        if (!_busy) _login();
                      },
                    ),
                    const SizedBox(height: 22),
                    MenuAction(
                      title: _busy ? 'SIGNING IN…' : 'SIGN IN',
                      icon: Icons.login_rounded,
                      onPressed: _busy ? null : _login,
                    ),
                    if (_error != null)
                      Text(
                        _error!,
                        style: const TextStyle(color: Colors.deepOrange),
                      ),
                    const Text(
                      'Use your school-approved teacher account. After the first download, saved student data remains available offline on this laptop.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Connected school: ${Uri.parse(widget.project).host}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
