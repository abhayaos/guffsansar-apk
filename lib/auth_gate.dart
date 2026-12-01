import 'package:material_ui/material_ui.dart';

import 'home_shell.dart';
import 'pages/login_page.dart';
import 'services/api_service.dart';

/// Cold-start gate: restores the saved session (cookies) and shows either
/// the login screen or the home shell. The splash overlay covers the first
/// 2.2s, so a quick restore never flashes.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _ready = false;
  bool _authed = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final ok = await ApiService.instance.restoreSession();
    if (!mounted) return;
    setState(() {
      _authed = ok;
      _ready = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      // Same backdrop as the splash so there's no visible cut if the
      // session check takes slightly longer than the splash timer.
      return const Scaffold(
        body: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: Color(0xFFF26A1B),
            ),
          ),
        ),
      );
    }
    return _authed ? const HomeScreen() : const LoginPage();
  }
}
