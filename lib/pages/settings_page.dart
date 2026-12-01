import 'package:material_ui/material_ui.dart';

import '../services/preferences_store.dart';
import '../services/theme_store.dart';
import '../util/app_theme.dart';

/// Settings screen reached from the profile gear and the drawer.
///
/// Appearance (light/dark theme) and Preferences apply live; tapping **Save**
/// persists them so they survive an app restart. Informational rows open their
/// own detail sheet so nothing is a dead tap.
///
/// Every color comes from [Theme.of] so the screen renders correctly in both
/// light and dark mode.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  // Draft preference values; committed to [PreferencesStore] on Save.
  bool _notifications = PreferencesStore.instance.notifications;
  bool _hideMature = PreferencesStore.instance.hideMature;
  bool _compactFeed = PreferencesStore.instance.compactFeed;

  bool _savingTheme = false;
  bool _savingPrefs = false;

  void _info(String title, String body) {
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: theme.colorScheme.onSurface,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                body,
                style: TextStyle(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _saveTheme() async {
    setState(() => _savingTheme = true);
    await ThemeStore.instance.save();
    if (!mounted) return;
    setState(() => _savingTheme = false);
    _snack('Appearance saved.');
  }

  Future<void> _savePreferences() async {
    setState(() => _savingPrefs = true);
    final prefs = PreferencesStore.instance;
    prefs
      ..setNotifications(_notifications)
      ..setHideMature(_hideMature)
      ..setCompactFeed(_compactFeed);
    await prefs.save();
    if (!mounted) return;
    setState(() => _savingPrefs = false);
    _snack('Preferences saved.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          // ── Appearance ───────────────────────────────────────────────
          const _Section('Appearance'),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 4),
            child: Text(
              'Choose a light theme or dark theme.',
              style: TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.6), fontSize: 12),
            ),
          ),
          for (final choice in ThemeChoice.values) _ThemeOption(choice: choice),
          _SaveButton(
            label: 'Save appearance',
            saving: _savingTheme,
            onPressed: _savingTheme ? null : _saveTheme,
          ),

          // ── Preferences ──────────────────────────────────────────────
          const _Section('Preferences'),
          _Toggle(
            icon: Icons.notifications_none,
            label: 'Notifications',
            subtitle: 'Replies and votes',
            value: _notifications,
            onChanged: (v) => setState(() => _notifications = v),
          ),
          _Toggle(
            icon: Icons.visibility_off_outlined,
            label: 'Hide mature posts',
            subtitle: 'Keep NSFW guff out of the feed',
            value: _hideMature,
            onChanged: (v) => setState(() => _hideMature = v),
          ),
          _Toggle(
            icon: Icons.view_agenda_outlined,
            label: 'Compact feed',
            subtitle: 'Tighter spacing between posts',
            value: _compactFeed,
            onChanged: (v) => setState(() => _compactFeed = v),
          ),
          _SaveButton(
            label: 'Save preferences',
            saving: _savingPrefs,
            onPressed: _savingPrefs ? null : _savePreferences,
          ),

          // ── Account ──────────────────────────────────────────────────
          const _Section('Account'),
          _Tile(
            icon: Icons.person_outline,
            label: 'Account settings',
            subtitle: 'Your Guff Sansar identity',
            onTap: () => _info(
              'Account settings',
              'Your name and username come from your Guff Sansar account.',
            ),
          ),
          _Tile(
            icon: Icons.lock_outline,
            label: 'Privacy & safety',
            subtitle: 'Who can see your posts',
            onTap: () => _info(
              'Privacy & safety',
              'Posts are anonymous on Guff. Your account stays private.',
            ),
          ),

          // ── About ────────────────────────────────────────────────────
          const _Section('About'),
          _Tile(
            icon: Icons.help_outline,
            label: 'Help',
            subtitle: 'Questions? We have answers.',
            onTap: () => _info('Help', 'Pull down on Home to refresh the feed.'),
          ),
          _Tile(
            icon: Icons.info_outline,
            label: 'About Guff Sansar',
            subtitle: 'Version $appVersion',
            onTap: () => _info('Guff Sansar', 'A place for honest guff.'),
          ),
        ],
      ),
    );
  }
}

/// App version shown in Settings → About. Keep in sync with pubspec `version`.
const String appVersion = '0.1.2';

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({required this.choice});

  final ThemeChoice choice;

  @override
  Widget build(BuildContext context) {
    final store = ThemeStore.instance;
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final selected = store.choice == choice;
        return ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 0),
          leading: Icon(
            choice.icon,
            color: selected ? AppTheme.accent : theme.colorScheme.onSurface.withValues(alpha: 0.55),
            size: 22,
          ),
          title: Text(
            choice.label,
            style: TextStyle(
              color: onSurface,
              fontSize: 14,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          trailing: Icon(
            selected ? Icons.radio_button_checked : Icons.radio_button_off,
            color: selected ? AppTheme.accent : theme.colorScheme.onSurface.withValues(alpha: 0.45),
            size: 20,
          ),
          onTap: () => store.select(choice),
        );
      },
    );
  }
}

/// A right-aligned accent "Save" button used to persist a Settings section.
class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.label, required this.saving, required this.onPressed});

  final String label;
  final bool saving;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
      child: Align(
        alignment: Alignment.centerRight,
        child: FilledButton.icon(
          onPressed: onPressed,
          icon: saving
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.check, size: 18),
          label: Text(saving ? 'Saving…' : label),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      child: Text(
        title,
        style: TextStyle(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      child: Row(
        children: [
          Icon(icon, color: onSurface.withValues(alpha: 0.7), size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: onSurface, fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: onSurface.withValues(alpha: 0.55), fontSize: 12),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: AppTheme.accent,
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    return ListTile(
      leading: Icon(icon, color: onSurface.withValues(alpha: 0.7), size: 22),
      title: Text(label, style: TextStyle(color: onSurface, fontSize: 14, fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle, style: TextStyle(color: onSurface.withValues(alpha: 0.55), fontSize: 12)),
      onTap: onTap,
    );
  }
}
