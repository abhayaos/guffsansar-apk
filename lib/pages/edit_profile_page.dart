import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import '../util/app_theme.dart';
import '../widgets/user_avatar.dart';

/// Result popped back to the caller after a successful save.
class EditProfileResult {
  const EditProfileResult({required this.name, required this.username});

  final String name;
  final String username;
}

/// Standalone Edit Profile screen.
///
/// Persists via `PATCH /api/auth/me`. Fields mirror the backend `User`
/// schema; server re-validates. Only allowed fields are sent; secrets are
/// never touched. On success pops with an [EditProfileResult].
class EditProfilePage extends StatefulWidget {
  const EditProfilePage({
    required this.initialName,
    this.initialUsername = '',
    super.key,
  });

  final String initialName;
  final String initialUsername;

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late final TextEditingController _name =
      TextEditingController(text: widget.initialName);
  late final TextEditingController _username =
      TextEditingController(text: widget.initialUsername);

  bool _saving = false;
  String? _error;

  /// Server `username` rule: 3–20 lowercase `[a-z0-9_-]`.
  static final RegExp _kUsernameRe = RegExp(r'^[a-z0-9_-]{3,20}$');

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    super.dispose();
  }

  String get _trimmedName => _name.text.trim();
  String get _usernameLc => _username.text.trim().toLowerCase();

  bool get _nameValid => _trimmedName.isNotEmpty && _trimmedName.length <= 60;
  bool get _usernameValid => _kUsernameRe.hasMatch(_usernameLc);

  bool get _changed =>
      _trimmedName != widget.initialName || _usernameLc != widget.initialUsername.toLowerCase();

  bool get _canSave => !_saving && _nameValid && _usernameValid && _changed;

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_nameValid) {
      setState(() => _error = 'Display name is required (max 60).');
      return;
    }
    if (!_usernameValid) {
      setState(() => _error = 'Username: 3–20 chars, a-z 0-9 _ -');
      return;
    }
    setState(() => _saving = true);
    try {
      final updated = await ApiService.instance.updateProfile(
        name: _trimmedName,
        username: _usernameLc,
      );
      if (!mounted) return;
      final serverName = (updated['name'] as String?)?.trim();
      final serverUsername = (updated['username'] as String?)?.trim();
      Navigator.of(context).pop(
        EditProfileResult(
          name: (serverName?.isNotEmpty ?? false) ? serverName! : _trimmedName,
          username: (serverUsername?.isNotEmpty ?? false) ? serverUsername! : _usernameLc,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.statusCode == 409
            ? 'That username is already taken.'
            : e.statusCode == 400
                ? (e.message.isNotEmpty ? e.message : 'Invalid input.')
                : (e.message.isNotEmpty ? e.message : 'Couldn’t save. Try again.');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = "Can't reach the server. Try again.";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final onSurface = scheme.onSurface;
    final muted = onSurface.withValues(alpha: 0.6);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        iconTheme: IconThemeData(color: onSurface),
        title: Text(
          'Edit profile',
          style: TextStyle(color: onSurface, fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
          children: [
            // ── Avatar preview ──────────────────────────────────────────
            Center(
              child: Column(
                children: [
                  UserAvatar(name: _trimmedName.isEmpty ? widget.initialName : _trimmedName, size: 76),
                  const SizedBox(height: 10),
                  Text(
                    _trimmedName.isEmpty ? 'Your name' : _trimmedName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: onSurface, fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '@${_usernameLc.isEmpty ? 'username' : _usernameLc}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: muted, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // ── Display name ────────────────────────────────────────────
            _SectionCard(
              title: 'Display name',
              child: TextField(
                controller: _name,
                maxLength: 60,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() {}),
                style: TextStyle(color: onSurface, fontSize: 15),
                decoration: InputDecoration(
                  labelText: 'Display name',
                  hintText: 'Your name',
                  prefixIcon: Icon(Icons.badge_outlined, color: muted, size: 20),
                  border: InputBorder.none,
                  counterStyle: TextStyle(color: muted, fontSize: 11),
                  labelStyle: TextStyle(color: muted),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // ── Username ────────────────────────────────────────────────
            _SectionCard(
              title: 'Username',
              subtitle: '3–20 · a-z 0-9 _ - · unique',
              child: TextField(
                controller: _username,
                maxLength: 20,
                textCapitalization: TextCapitalization.none,
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _canSave ? _save() : null,
                style: TextStyle(color: onSurface, fontSize: 15),
                decoration: InputDecoration(
                  labelText: 'Username',
                  hintText: 'cool_alias',
                  prefixText: 'u/',
                  prefixStyle: TextStyle(color: muted, fontSize: 15),
                  prefixIcon: Icon(Icons.alternate_email, color: muted, size: 20),
                  border: InputBorder.none,
                  counterStyle: TextStyle(color: muted, fontSize: 11),
                  labelStyle: TextStyle(color: muted),
                  suffixIcon: _usernameValid
                      ? const Icon(Icons.check_circle, color: Color(0xFF3BA55D), size: 20)
                      : null,
                ),
              ),
            ),

            if (_error != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.error.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: scheme.error.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: scheme.error, size: 18),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_error!, style: TextStyle(color: scheme.error, fontSize: 12.5))),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 22),
            // ── Save / Cancel ───────────────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _saving ? null : () => Navigator.of(context).maybePop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: onSurface,
                      side: BorderSide(color: scheme.outline, width: 1.5),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Cancel', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _canSave ? _save : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accent,
                      foregroundColor: scheme.onPrimary,
                      disabledBackgroundColor: scheme.outline,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: _saving
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Text('Save', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Rounded dark card wrapping one field, with a title + optional subtitle.
class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, this.subtitle, required this.child});

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(color: scheme.onSurface.withValues(alpha: 0.6), fontSize: 11.5, fontWeight: FontWeight.w700)),
          if (subtitle != null)
            Text(subtitle!, style: TextStyle(color: scheme.onSurface.withValues(alpha: 0.5), fontSize: 10.5)),
          child,
        ],
      ),
    );
  }
}
