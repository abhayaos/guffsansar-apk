import 'package:material_ui/material_ui.dart';

import '../models/invite.dart';
import '../services/api_service.dart';
import '../services/pending_invite.dart';
import '../home_shell.dart';
import 'home_page.dart';
import 'login_page.dart';

/// Private-community invite redemption (Android guide §4).
///
/// Reached via deep link `https://<app-host>/invite/<24-char-token>` (or a
/// legacy `?invite=<token>` URL, redirected here). The raw token is used
/// once and never re-displayed; clearing it from the back stack happens on
/// successful redemption.
class InvitePage extends StatefulWidget {
  const InvitePage({required this.token, super.key});

  /// 24-char invite token (last path segment / `?invite=` value).
  final String token;

  @override
  State<InvitePage> createState() => _InvitePageState();
}

class _InvitePageState extends State<InvitePage> {
  InvitePreview? _preview;
  bool _loading = true;
  String? _error;
  int? _errorStatus;

  final _alias = TextEditingController();
  String? _aliasError;
  AliasAvailability? _availability;
  bool _checkingAlias = false;
  bool _redeeming = false;

  @override
  void initState() {
    super.initState();
    PendingInvite.token = widget.token; // resume after login
    _load();
  }

  @override
  void dispose() {
    _alias.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _errorStatus = null;
    });
    try {
      final preview = await ApiService.instance.invitePreview(widget.token);
      if (!mounted) return;
      setState(() {
        _preview = preview;
        _loading = false;
      });
      // Prefill a suggested alias; server re-validates.
      if (_alias.text.isEmpty) _alias.text = _suggestAlias(preview.community.name);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _messageFor(e);
        _errorStatus = e.statusCode;
      });
    }
  }

  String _messageFor(ApiException e) {
    switch (e.statusCode) {
      case 404:
        return 'This invite is invalid, expired, or has been revoked.';
      case 410:
        return 'This invite has already been used up.';
      case 401:
        return 'Please log in to accept this invite.';
      case 403:
        return 'You can’t join this community with this invite.';
      default:
        return e.message.isNotEmpty ? e.message : 'Couldn’t load this invite.';
    }
  }

  String _suggestAlias(String community) {
    final n = community.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_-]'), '');
    // leave room for a distinguishing suffix; server checks availability
    return n.length > 14 ? n.substring(0, 14) : n;
  }

  Future<void> _checkAlias(String raw) async {
    final community = _preview?.community.name ?? '';
    if (community.isEmpty) return;
    final alias = AliasRules.normalize(raw);
    if (!AliasRules.isValidFormat(alias)) {
      setState(() {
        _availability = null;
        _aliasError = '3–20 chars: a-z 0-9 _ -';
      });
      return;
    }
    if (AliasRules.isReserved(alias)) {
      setState(() {
        _availability = null;
        _aliasError = 'That name is reserved.';
      });
      return;
    }
    setState(() {
      _checkingAlias = true;
      _aliasError = null;
    });
    try {
      final availability = await ApiService.instance.checkAlias(community, alias);
      if (!mounted) return;
      setState(() {
        _availability = availability;
        _checkingAlias = false;
        if (!availability.valid) {
          _aliasError = '3–20 chars: a-z 0-9 _ -';
        } else if (!availability.available) {
          _aliasError = 'That alias is taken in this community.';
        } else {
          _aliasError = null;
        }
      });
    } on ApiException catch (_) {
      if (!mounted) return;
      setState(() {
        _checkingAlias = false;
        _availability = null; // server re-checks on redeem anyway
      });
    }
  }

  Future<void> _redeem() async {
    final community = _preview?.community.name ?? '';
    final alias = AliasRules.normalize(_alias.text);
    if (!AliasRules.isValidFormat(alias)) {
      setState(() => _aliasError = '3–20 chars: a-z 0-9 _ -');
      return;
    }
    if (AliasRules.isReserved(alias)) {
      setState(() => _aliasError = 'That name is reserved.');
      return;
    }
    setState(() {
      _redeeming = true;
      _aliasError = null;
    });
    try {
      final result = await ApiService.instance.redeemInvite(widget.token, alias);
      if (!mounted) return;
      PendingInvite.token = null; // clear token from the back stack
      _snack('Joined as @${result.alias.isEmpty ? alias : result.alias}');
      final name = result.communityName.isNotEmpty ? result.communityName : community;
      // Navigate to g/<community.name>; clear the token route off the stack.
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => CommunityFeedPage(communityName: name)),
        (route) => false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _redeeming = false;
        switch (e.statusCode) {
          case 400:
            _aliasError = 'Invalid alias.';
          case 409:
            _aliasError = 'That alias is taken in this community.';
          case 403:
            _aliasError = 'Invite expired, already used, revoked, or community full.';
          case 410:
            _aliasError = 'This invite has already been used up.';
          case 404:
            _aliasError = 'This invite is invalid or expired.';
          default:
            _aliasError = e.message;
        }
      });
    }
  }

  void _logIn() {
    // Keep the token; HomeScreen resumes /invite after login.
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const LoginPage()),
    );
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1E2530),
          content: Text(message, style: const TextStyle(color: Colors.white, fontSize: 13)),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('Join community', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.4, color: Color(0xFFF26A1B)));
    }
    final preview = _preview;
    if (preview == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _errorStatus == 410 ? Icons.link_off : Icons.error_outline,
                color: const Color(0xFF8E8E93),
                size: 44,
              ),
              const SizedBox(height: 12),
              Text(
                _error ?? 'Couldn’t load this invite.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4),
              ),
              if (_errorStatus == 401) ...[
                const SizedBox(height: 18),
                _Button(label: 'Log in', onTap: _logIn),
              ] else ...[
                const SizedBox(height: 18),
                _Button(label: 'Try again', onTap: _load, outlined: true),
              ],
            ],
          ),
        ),
      );
    }

    final loggedIn = ApiService.instance.isLoggedIn;
    final canSubmit = loggedIn &&
        !_redeeming &&
        !_checkingAlias &&
        AliasRules.isValidFormat(AliasRules.normalize(_alias.text)) &&
        !AliasRules.isReserved(AliasRules.normalize(_alias.text)) &&
        _aliasError == null;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // Community preview.
        Row(
          children: [
            _Avatar(name: preview.community.name, avatar: preview.community.avatar),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'g/${preview.community.name}',
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${preview.community.memberCount} member${preview.community.memberCount == 1 ? '' : 's'} · private',
                    style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 12.5),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (preview.community.description.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(preview.community.description, style: const TextStyle(color: Color(0xFFB7BFC9), fontSize: 13.5, height: 1.45)),
        ],
        const SizedBox(height: 14),
        _InviteChip(mode: preview.invite.mode, expiry: preview.invite.expiry),
        const SizedBox(height: 22),
        if (!loggedIn) ...[
          const Text(
            'Log in to accept this invite.',
            style: TextStyle(color: Colors.white, fontSize: 14),
          ),
          const SizedBox(height: 12),
          _Button(label: 'Log in', onTap: _logIn),
        ] else ...[
          const Text(
            'Pick your alias in this community. Only your alias is shown; your account name stays private.',
            style: TextStyle(color: Color(0xFF8E8E93), fontSize: 12.5, height: 1.4),
          ),
          const SizedBox(height: 12),
          // Alias field + live check.
          TextField(
            controller: _alias,
            onChanged: (v) {
              setState(() => _aliasError = null);
              _checkAlias(v);
            },
            onSubmitted: (_) => canSubmit ? _redeem() : null,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            maxLength: AliasRules.maxLength,
            decoration: InputDecoration(
              counterText: '',
              labelText: 'Alias (3–20, a-z 0-9 _ -)',
              labelStyle: const TextStyle(color: Color(0xFF8E8E93)),
              prefixText: '@',
              prefixStyle: const TextStyle(color: Color(0xFF8E8E93)),
              suffixIcon: _checkingAlias
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFF26A1B))),
                    )
                  : (_aliasError == null && _availability?.available == true
                      ? const Icon(Icons.check_circle, color: Color(0xFF3BA55D), size: 20)
                      : null),
              enabledBorder: const OutlineInputBorder(borderSide: BorderSide(color: Color(0xFF3D4654))),
              focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: Color(0xFFF26A1B))),
            ),
          ),
          if (_aliasError != null) ...[
            const SizedBox(height: 6),
            Text(_aliasError!, style: const TextStyle(color: Color(0xFFF4511E), fontSize: 12)),
          ],
          const SizedBox(height: 18),
          _Button(label: 'Join community', onTap: canSubmit ? _redeem : null, busy: _redeeming),
        ],
      ],
    );
  }
}

class _Button extends StatelessWidget {
  const _Button({required this.label, required this.onTap, this.outlined = false, this.busy = false});

  final String label;
  final VoidCallback? onTap;
  final bool outlined;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !busy;
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 13),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: outlined ? Colors.transparent : (enabled ? const Color(0xFFF26A1B) : const Color(0xFF3D4654)),
          borderRadius: BorderRadius.circular(12),
          border: outlined ? Border.all(color: const Color(0xFF3D4654), width: 1.5) : null,
        ),
        child: busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Text(
                label,
                style: TextStyle(
                  color: outlined ? Colors.white : (enabled ? Colors.white : const Color(0xFF8E8E93)),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }
}

class _InviteChip extends StatelessWidget {
  const _InviteChip({required this.mode, required this.expiry});

  final InviteMode mode;
  final String expiry;

  @override
  Widget build(BuildContext context) {
    final label = mode == InviteMode.single ? 'One-time invite' : 'Reusable invite';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF141C2B),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF3D4654)),
      ),
      child: Text(
        expiry.isEmpty ? label : '$label · expires $expiry',
        style: const TextStyle(color: Color(0xFFB7BFC9), fontSize: 11.5, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.avatar});

  final String name;
  final String avatar;

  @override
  Widget build(BuildContext context) {
    final letter = name.isEmpty ? '?' : name.substring(0, 1).toUpperCase();
    return Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFF141C2B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF3D4654)),
      ),
      child: Text(letter, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
    );
  }
}

/// `g/<community.name>` feed reached after redeeming an invite.
class CommunityFeedPage extends StatefulWidget {
  const CommunityFeedPage({required this.communityName, super.key});

  final String communityName;

  @override
  State<CommunityFeedPage> createState() => _CommunityFeedPageState();
}

class _CommunityFeedPageState extends State<CommunityFeedPage> {
  late final ValueNotifier<String?> _community = ValueNotifier<String?>(widget.communityName);

  @override
  void dispose() {
    _community.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text('g/${widget.communityName}', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
        iconTheme: const IconThemeData(color: Colors.white),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const HomeScreen()),
            (route) => false,
          ),
        ),
      ),
      body: SafeArea(child: HomePage(communityFilter: _community)),
    );
  }
}
