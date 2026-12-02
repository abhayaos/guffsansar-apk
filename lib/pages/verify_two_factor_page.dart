import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../home_shell.dart';
import '../services/api_service.dart';
import '../widgets/auth_fields.dart';

/// Second login step for accounts with authenticator 2FA enabled.
///
/// The backend `/api/auth/login` (or Google) answered `requires2FA: true`
/// with a 5-minute single-use `challenge`; here the user enters a live
/// 6-digit authenticator code OR one unused backup code. On success the
/// backend issues the full session (`POST /api/auth/2fa/verify`).
class VerifyTwoFactorPage extends StatefulWidget {
  const VerifyTwoFactorPage({super.key, required this.challenge});

  /// Short-lived token from `/api/auth/login`'s `requires2FA` response.
  final String challenge;

  @override
  State<VerifyTwoFactorPage> createState() => _VerifyTwoFactorPageState();
}

class _VerifyTwoFactorPageState extends State<VerifyTwoFactorPage> {
  final _code = TextEditingController();
  final _backup = TextEditingController();

  bool _loading = false;
  bool _useBackup = false;
  bool _expired = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    _backup.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final code = _code.text.trim();
    final backup = _backup.text.trim();

    if (_useBackup) {
      if (backup.isEmpty) {
        setState(() => _error = 'Enter a backup code');
        return;
      }
    } else if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _error = 'Enter the 6-digit code');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await ApiService.instance.twoFactorVerify(
        challenge: widget.challenge,
        token: _useBackup ? null : code,
        backupCode: _useBackup ? backup : null,
      );
      if (!mounted) return;
      _goHome();
    } on ApiException catch (e) {
      if (!mounted) return;
      final msg = e.message;
      setState(() {
        _loading = false;
        _error = msg;
        // Backend: "Challenge expired — log in again" / "Session revoked".
        _expired = msg.toLowerCase().contains('expired') ||
            msg.toLowerCase().contains('revoked');
      });
      if (!_useBackup) _code.clear();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Something went wrong. Please try again.';
      });
    }
  }

  void _toggleBackup() {
    setState(() {
      _useBackup = !_useBackup;
      _error = null;
    });
  }

  void _goHome() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFFF26A1B);

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed:
                            _loading ? null : () => Navigator.of(context).pop(),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 40,
                          height: 40,
                        ),
                        icon: const Icon(
                          Icons.arrow_back_ios_new,
                          color: Colors.white,
                          size: 19,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Brand row: orange chat dot + name (same as login).
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent,
                        ),
                        child: const Icon(
                          Icons.chat_bubble_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 11),
                      const Text(
                        'Guff Sansar',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 30),
                  const Text(
                    'Two-factor authentication',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 29,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _useBackup
                        ? 'Enter one of your unused backup codes.\nEach code works once.'
                        : 'Enter the 6-digit code from your authenticator app.',
                    style: const TextStyle(
                      color: Color(0xFF9E9E9E),
                      fontSize: 15,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 26),
                  if (_error != null) ...[
                    AuthError(message: _error!),
                    const SizedBox(height: 18),
                  ],
                  if (_useBackup)
                    AuthTextField(
                      label: 'Backup code',
                      controller: _backup,
                      hint: 'XXXX-XXXX',
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.done,
                      enabled: !_loading,
                      inputFormatters: [LengthLimitingTextInputFormatter(32)],
                      onSubmitted: (_) => _verify(),
                    )
                  else
                    AuthTextField(
                      label: 'Verification code',
                      controller: _code,
                      hint: '••••••',
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      enabled: !_loading,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      onSubmitted: (_) => _verify(),
                      validator: (v) =>
                          RegExp(r'^\d{6}$').hasMatch((v ?? '').trim())
                              ? null
                              : 'Enter the 6-digit code',
                    ),
                  const SizedBox(height: 26),
                  AuthButton(
                    label: _useBackup ? 'Verify backup code' : 'Verify',
                    loading: _loading,
                    onPressed: _loading || _expired ? null : _verify,
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: GestureDetector(
                      onTap: _loading ? null : _toggleBackup,
                      child: Text(
                        _useBackup
                            ? 'Use authenticator code instead'
                            : 'Use a backup code instead',
                        style: const TextStyle(
                          color: accent,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  if (_expired) ...[
                    const SizedBox(height: 18),
                    Center(
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: const Text(
                          'Back to log in',
                          style: TextStyle(
                            color: Color(0xFF8E8E93),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
