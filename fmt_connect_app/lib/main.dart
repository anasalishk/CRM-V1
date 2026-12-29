import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'screens/home.dart';
import 'screens/login.dart';
import 'services/media_cache.dart';
import 'services/repo.dart';
import 'services/settings.dart';
import 'theme.dart';
import 'widgets/common.dart';
import 'widgets/media.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await AppSettings.init();
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    anonKey: AppConfig.supabaseAnonKey,
  );
  runApp(const FmtConnectApp());
}

class FmtConnectApp extends StatelessWidget {
  const FmtConnectApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) => MaterialApp(
        title: 'FMT Connect',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: AppSettings.instance.themeMode,
        home: const AuthGate(),
      ),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final StreamSubscription<AuthState> _sub;
  bool _signedIn = Supabase.instance.client.auth.currentSession != null;
  bool _profileReady = false;

  @override
  void initState() {
    super.initState();
    if (_signedIn) _loadProfile();
    _sub = Supabase.instance.client.auth.onAuthStateChange.listen((s) {
      final now = s.session != null;
      if (now != _signedIn) {
        setState(() {
          _signedIn = now;
          _profileReady = false;
        });
        if (now) {
          _loadProfile();
        } else {
          Repo.profile = null;
          ImageBubble.forgetAll();
          MediaCache.clear();
        }
      }
    });
  }

  Future<void> _loadProfile() async {
    try {
      await Repo.loadProfile();
    } catch (_) {}
    if (mounted) setState(() => _profileReady = true);
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (!_signedIn) {
      child = const LoginScreen();
    } else if (!_profileReady) {
      child = const _Splash();
    } else {
      child = const HomeShell();
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      child: KeyedSubtree(key: ValueKey('$_signedIn$_profileReady'), child: child),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion(
      value: overlayStyle(Theme.of(context).brightness),
      child: Scaffold(
        backgroundColor: ChatColors.of(context).header,
        body: const Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            FmtLogo(size: 38, onDark: true),
            SizedBox(height: 32),
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                  strokeWidth: 2.4, color: Fmt.orangeF),
            ),
          ]),
        ),
      ),
    );
  }
}
