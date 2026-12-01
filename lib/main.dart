import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_gate.dart';
import 'pages/invite_page.dart';
import 'services/deep_link_service.dart';
import 'services/preferences_store.dart';
import 'services/theme_store.dart';
import 'splash.dart';
import 'util/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Stay in portrait even when the device's auto-rotate switch is on.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // Restore saved appearance + preferences before first frame.
  await ThemeStore.instance.load();
  await PreferencesStore.instance.load();
  runApp(const MainApp());
}

class MainApp extends StatefulWidget {
  const MainApp({super.key});

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  bool _showSplash = true;
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<String>? _inviteSub;

  @override
  void initState() {
    super.initState();
    // Keep the splash on screen briefly, like a production app,
    // then cross-fade into the home screen.
    Timer(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _showSplash = false);
    });
    _wireDeepLinks();
  }

  @override
  void dispose() {
    _inviteSub?.cancel();
    super.dispose();
  }

  /// Android deep links (App Links / `onNewIntent`): `/invite/<token>` and
  /// legacy `?invite=<token>`. Cold-start initial link is replayed once.
  Future<void> _wireDeepLinks() async {
    final deepLinks = DeepLinkService.instance;
    deepLinks.startListening();
    _inviteSub = deepLinks.inviteTokens.listen(_openInvite);
    final initial = await deepLinks.initialLink();
    if (initial == null) return;
    final token = DeepLinkService.extractInviteToken(initial);
    if (token != null) _openInvite(token);
  }

  void _openInvite(String token) {
    // Let the splash + auth restore finish, then push the invite screen.
    Future<void>.delayed(const Duration(milliseconds: 300), () {
      _navigatorKey.currentState?.pushNamed(AppRoutes.inviteRoute(token));
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeStore.instance,
      builder: (context, _) => MaterialApp(
        title: 'Guff Sansar',
        debugShowCheckedModeBanner: false,
        navigatorKey: _navigatorKey,
        themeMode: ThemeStore.instance.themeMode,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        onGenerateRoute: _onGenerateRoute,
        home: Stack(
          children: [
            // Decides login vs home by restoring the saved session.
            const AuthGate(),
            // Fades the splash out over the home screen instead of a hard cut.
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 600),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeOut,
              child: _showSplash
                  ? const SplashView(key: ValueKey('splash'))
                  : const SizedBox.shrink(key: ValueKey('no-splash')),
            ),
          ],
        ),
      ),
    );
  }

  Route<dynamic>? _onGenerateRoute(RouteSettings settings) {
    final name = settings.name ?? '';
    // /invite/<token> (and legacy ?invite=<token> redirects resolved to it).
    final token = DeepLinkService.extractInviteToken(name);
    if (name.startsWith('/invite/') && token != null) {
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => InvitePage(token: token),
      );
    }
    return null;
  }
}
