import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import '../util/app_theme.dart';

/// Settings â†’ Two-factor authentication.
///
/// Turn an authenticator app (Google Authenticator, Authy, 1Password, â€¦)
/// on/off for the signed-in account. Backed by `POST /api/auth/2fa/*`:
///
/// * **setup** â€” stores a pending encrypted secret, returns a QR + manual
///   key; nothing is enforced yet;
/// * **enable** â€” confirm a live 6-digit code; 2FA turns on and 10
///   single-use backup codes are shown ONCE;
/// * **disable** â€” prove with a live code or the account password.
class TwoFactorPage extends StatefulWidget {
  const TwoFactorPage({super.key});

  @override
  State<TwoFactorPage> createState() => _TwoFactorPageState();
}

class _TwoFactorPageState extends State<TwoFactorPage> {
  final _setupCode = TextEditingController();
  final _disableCode = TextEditingController();
  final _disablePassword = TextEditingController();

  bool _loading = true;
  bool _busy = false;
  bool _enabled = false;
  String? _error;

  // Pending setup (secret not yet confirmed with a live code).
  bool _setupStarted = false;
  String? _manualKey;
  String? _otpauthUrl;
  Uint8List? _qrPng;

  // Backup codes from a just-completed enable â€” shown exactly once.
  List<String> _backupCodes = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _setupCode.dispose();
    _disableCode.dispose();
    _disablePassword.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    // Show cached state immediately and unblock the UI; reconcile with the
    // server afterwards. `_loading=false` must not hang on a slow/absent
    // `/api/auth/me`.
    _enabled = ApiService.instance.twoFactorEnabled;
    _loading = false;
    try {
      await ApiService.instance.refreshMe();
    } catch (_) {
      /* fall back to whatever is cached locally */
    }
    if (!mounted) return;
    setState(() => _enabled = ApiService.instance.twoFactorEnabled);
  }

  // â”€â”€ Setup â†’ enable â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<void> _startSetup() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await ApiService.instance.twoFactorSetup();
      if (!mounted) return;
      setState(() {
        _setupStarted = true;
        _manualKey = (res['manualKey'] as String?)?.trim();
        _otpauthUrl = res['otpauthUrl'] as String?;
        _qrPng = _decodeQrDataUrl(res['qrDataUrl'] as String?);
        _setupCode.clear();
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmEnable() async {
    final code = _setupCode.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _error = 'Enter the 6-digit code');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final backupCodes = await ApiService.instance.twoFactorEnable(token: code);
      if (!mounted) return;
      setState(() {
        _enabled = true;
        _setupStarted = false;
        _manualKey = null;
        _otpauthUrl = null;
        _qrPng = null;
        _backupCodes = backupCodes;
        _setupCode.clear();
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // â”€â”€ Disable â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<void> _disable() async {
    final token = _disableCode.text.trim();
    final password = _disablePassword.text;
    if (token.isEmpty && password.isEmpty) {
      setState(
        () => _error = 'Enter a 6-digit code or your account password',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ApiService.instance.twoFactorDisable(
        token: token.isEmpty ? null : token,
        password: password.isEmpty ? null : password,
      );
      if (!mounted) return;
      setState(() {
        _enabled = false;
        _backupCodes = const [];
        _disableCode.clear();
        _disablePassword.clear();
      });
      _snack('Two-factor authentication turned off');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // â”€â”€ Helpers â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  /// `data:image/png;base64,â€¦` â†’ raw PNG bytes for `Image.memory`.
  static Uint8List? _decodeQrDataUrl(String? url) {
    if (url == null || !url.startsWith('data:image')) return null;
    final comma = url.indexOf(',');
    if (comma < 0) return null;
    try {
      return base64Decode(url.substring(comma + 1));
    } catch (_) {
      return null;
    }
  }

  /// Base32 key shown in groups of four for easier manual entry.
  static String _grouped(String key) => key
      .replaceAll(RegExp(r'[\s=]'), '')
      .replaceAllMapped(RegExp('.{1,4}'), (m) => '${m[0]} ')
      .trim();

  Future<void> _copy(String text, String what) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    _snack('$what copied');
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  // â”€â”€ UI â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    return Scaffold(
      appBar: AppBar(title: const Text('Two-factor authentication')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
              children: [
                _statusCard(theme),
                const SizedBox(height: 16),
                if (_error != null) ...[
                  _ErrorBanner(message: _error!),
                  const SizedBox(height: 16),
                ],
                if (_backupCodes.isNotEmpty)
                  _backupCodesCard(theme)
                else if (!_enabled)
                  ..._setupSection(theme)
                else
                  _disableSection(theme),
                const SizedBox(height: 24),
                Text(
                  'The second factor uses a standard authenticator app '
                  '(TOTP, 6-digit codes every 30 seconds). Backup codes are '
                  'shown once and each works a single time.',
                  style: TextStyle(
                    color: onSurface.withValues(alpha: 0.5),
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _statusCard(ThemeData theme) {
    final onSurface = theme.colorScheme.onSurface;
    final on = _enabled;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(
            on ? Icons.shield : Icons.shield_outlined,
            color: on ? AppTheme.accent : onSurface.withValues(alpha: 0.6),
            size: 28,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  on
                      ? 'Two-factor authentication is on'
                      : 'Two-factor authentication is off',
                  style: TextStyle(
                    color: onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  on
                      ? 'A 6-digit code from your authenticator app is '
                            'required at every login.'
                      : 'Add an authenticator app for an extra layer of '
                            'security at login.',
                  style: TextStyle(
                    color: onSurface.withValues(alpha: 0.6),
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _setupSection(ThemeData theme) {
    final onSurface = theme.colorScheme.onSurface;
    if (!_setupStarted) {
      return [
        FilledButton.icon(
          onPressed: _busy ? null : _startSetup,
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.qr_code_2, size: 18),
          label: Text(_busy ? 'Preparingâ€¦' : 'Set up two-factor authentication'),
        ),
      ];
    }

    final key = _manualKey ?? '';
    return [
      Text(
        '1. Scan this QR code with your authenticator app',
        style: TextStyle(color: onSurface, fontSize: 14, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 4),
      Text(
        'Google Authenticator, Authy, 1Password, Microsoft Authenticatorâ€¦',
        style: TextStyle(color: onSurface.withValues(alpha: 0.55), fontSize: 12),
      ),
      const SizedBox(height: 14),
      if (_qrPng != null)
        Center(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Image.memory(_qrPng!, width: 200, height: 200),
          ),
        )
      else
        _InfoLine(
          icon: Icons.info_outline,
          text: "Couldn't render the QR â€” use the manual key below.",
        ),
      const SizedBox(height: 16),
      if (key.isNotEmpty) ...[
        Text(
          "Can't scan? Enter this key manually",
          style: TextStyle(color: onSurface, fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Row(
            children: [
              Expanded(
                child: SelectableText(
                  _grouped(key),
                  style: TextStyle(
                    color: onSurface,
                    fontSize: 14,
                    fontFamily: 'monospace',
                    letterSpacing: 1.2,
                    height: 1.5,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Copy key',
                onPressed: () => _copy(key, 'Key'),
                icon: const Icon(Icons.copy, size: 18),
              ),
            ],
          ),
        ),
        if (_otpauthUrl != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _copy(_otpauthUrl!, 'Setup link'),
              icon: const Icon(Icons.link, size: 16),
              label: const Text('Copy setup link', style: TextStyle(fontSize: 12)),
            ),
          ),
        const SizedBox(height: 8),
      ],
      const SizedBox(height: 16),
      Text(
        '2. Enter the 6-digit code shown in your app',
        style: TextStyle(color: onSurface, fontSize: 14, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _setupCode,
        enabled: !_busy,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.oneTimeCode],
        maxLength: 6,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onSubmitted: (_) => _confirmEnable(),
        style: TextStyle(color: onSurface, fontSize: 18, letterSpacing: 4),
        decoration: const InputDecoration(
          hintText: 'â€¢â€¢â€¢â€¢â€¢â€¢',
          counterText: '',
          border: InputBorder.none,
        ),
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                        _setupStarted = false;
                        _manualKey = null;
                        _otpauthUrl = null;
                        _qrPng = null;
                        _error = null;
                      }),
              child: const Text('Cancel'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(
              onPressed: _busy ? null : _confirmEnable,
              child: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Verify & enable'),
            ),
          ),
        ],
      ),
    ];
  }

  Widget _backupCodesCard(ThemeData theme) {
    final onSurface = theme.colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.accent.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_user, color: AppTheme.accent, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Two-factor authentication is on',
                  style: TextStyle(color: onSurface, fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Save your backup codes NOW â€” they are shown only once. '
            'Each code can be used a single time if you lose your '
            'authenticator.',
            style: TextStyle(color: onSurface.withValues(alpha: 0.7), fontSize: 12, height: 1.5),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in _backupCodes)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  child: Text(
                    c,
                    style: TextStyle(
                      color: onSurface,
                      fontSize: 13,
                      fontFamily: 'monospace',
                      letterSpacing: 1.1,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () => _copy(_backupCodes.join('\n'), 'Backup codes'),
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Copy all'),
              ),
              const SizedBox(width: 12),
              FilledButton(
                onPressed: () => setState(() => _backupCodes = const []),
                child: const Text("I've saved my codes"),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _disableSection(ThemeData theme) {
    final onSurface = theme.colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Turn off 2FA',
            style: TextStyle(color: onSurface, fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Confirm with a 6-digit code from your app OR your account '
            'password.',
            style: TextStyle(color: onSurface.withValues(alpha: 0.55), fontSize: 12),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _disableCode,
            enabled: !_busy,
            keyboardType: TextInputType.number,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: TextStyle(color: onSurface, fontSize: 15),
            decoration: const InputDecoration(
              hintText: '6-digit code',
              counterText: '',
              border: InputBorder.none,
            ),
          ),
          const SizedBox(height: 8),
          Text('or', style: TextStyle(color: onSurface.withValues(alpha: 0.45), fontSize: 12)),
          const SizedBox(height: 8),
          TextField(
            controller: _disablePassword,
            enabled: !_busy,
            obscureText: true,
            style: TextStyle(color: onSurface, fontSize: 15),
            decoration: const InputDecoration(
              hintText: 'Account password',
              border: InputBorder.none,
            ),
            onSubmitted: (_) => _disable(),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _disable,
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.shield_outlined, size: 18),
              label: Text(_busy ? 'Turning offâ€¦' : 'Turn off two-factor authentication'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: theme.colorScheme.error, size: 18),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: theme.colorScheme.onErrorContainer,
                fontSize: 13,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }
}


