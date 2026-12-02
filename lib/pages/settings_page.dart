import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import '../services/preferences_store.dart';
import '../services/theme_store.dart';
import '../util/app_theme.dart';
import '../util/logout.dart';
import '../widgets/lucide_icons.dart';
import 'two_factor_page.dart';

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

  bool _savingTheme = false;
  bool _savingPrefs = false;
  bool _savingAll = false;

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
      ..setHideMature(_hideMature);
    await prefs.save();
    if (!mounted) return;
    setState(() => _savingPrefs = false);
    _snack('Preferences saved.');
  }

  /// Reddit-style single Save: persists appearance + preferences together.
  Future<void> _saveAll() async {
    setState(() => _savingAll = true);
    final prefs = PreferencesStore.instance;
    prefs
      ..setNotifications(_notifications)
      ..setHideMature(_hideMature);
    await prefs.save();
    await ThemeStore.instance.save();
    if (!mounted) return;
    setState(() => _savingAll = false);
    _snack('Settings saved.');
  }

  Future<void> _openTwoFactor() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const TwoFactorPage()),
    );
    if (!mounted) return;
    setState(() {}); // re-read ApiService.twoFactorEnabled for the tile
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
          // Ã¢â€â‚¬Ã¢â€â‚¬ Appearance Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬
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

          // Ã¢â€â‚¬Ã¢â€â‚¬ Preferences Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬
          const _Section('Preferences'),
          _Toggle(
            icon: const BellIcon(size: 22, color: AppTheme.gray),
            label: 'Notifications',
            subtitle: 'Replies and votes',
            value: _notifications,
            onChanged: (v) => setState(() => _notifications = v),
          ),
          _Toggle(
            icon: const EyeOffIcon(size: 22, color: AppTheme.gray),
            label: 'Hide mature posts',
            subtitle: 'Keep NSFW guff out of the feed',
            value: _hideMature,
            onChanged: (v) => setState(() => _hideMature = v),
          ),
          _SaveButton(
            label: 'Save preferences',
            saving: _savingPrefs,
            onPressed: _savingPrefs ? null : _savePreferences,
          ),

          // Ã¢â€â‚¬Ã¢â€â‚¬ Account Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬
          const _Section('Account'),
          _Tile(
            icon: const UserIcon(size: 22, color: AppTheme.gray),
            label: 'Account settings',
            subtitle: 'Your Guff Sansar identity',
            onTap: () => _info(
              'Account settings',
              'Your name and username come from your Guff Sansar account.',
            ),
          ),
          _Tile(
            icon: const ShieldIcon(size: 22, color: AppTheme.gray),
            label: 'Two-factor authentication',
            subtitle: ApiService.instance.twoFactorEnabled
                ? 'Authenticator app is on'
                : 'Add a second layer of security',
            onTap: _openTwoFactor,
          ),
          _Tile(
            icon: const LockIcon(size: 22, color: AppTheme.gray),
            label: 'Privacy & safety',
            subtitle: 'Who can see your posts',
            onTap: () => _info(
              'Privacy & safety',
              'Posts are anonymous on Guff. Your account stays private.',
            ),
          ),

          // Ã¢â€â‚¬Ã¢â€â‚¬ About Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬
          // Reddit-style single Save for appearance + preferences.
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
            child: FilledButton.icon(
              onPressed: _savingAll ? null : _saveAll,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.redditOrange,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              ),
              icon: _savingAll
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const SaveIcon(size: 18, color: Colors.white),
              label: Text(_savingAll ? 'SavingÃ¢â‚¬Â¦' : 'Save'),
            ),
          ),

          // Ã¢â€â‚¬Ã¢â€â‚¬ About Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬
          // Reddit-style log out (also shown in the app drawer).
          const SizedBox(height: 8),
          _Tile(
            icon: const Icon(Icons.logout, size: 22, color: Color(0xFFF4511E)),
            label: 'Log out',
            subtitle: 'Sign out of your Guff Sansar account',
            onTap: () => confirmAndLogout(context),
          ),

          const _Section('About'),
          _Tile(
            icon: const HelpCircleIcon(size: 22, color: AppTheme.gray),
            label: 'Help',
            subtitle: 'Questions? We have answers.',
            onTap: () => _info('Help', 'Pull down on Home to refresh the feed.'),
          ),
          _Tile(
            icon: const InfoIcon(size: 22, color: AppTheme.gray),
            label: 'About Guff Sansar',
            subtitle: 'Version $appVersion',
            onTap: () => _info('Guff Sansar', 'A place for honest guff.'),
          ),
        ],
      ),
    );
  }
}

/// App version shown in Settings Ã¢â€ â€™ About. Keep in sync with pubspec `version`.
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
          style: FilledButton.styleFrom(backgroundColor: AppTheme.redditOrange, foregroundColor: Colors.white),
          icon: saving
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const CheckIcon(size: 18, color: Colors.white),
          label: Text(saving ? 'SavingÃ¢â‚¬Â¦' : label),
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

  final Widget icon;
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
          icon,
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
            activeThumbColor: AppTheme.redditOrange,
            activeTrackColor: AppTheme.redditOrange.withValues(alpha: 0.4),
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

  final Widget icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    return Column(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          leading: icon,
          title: Text(label, style: TextStyle(color: onSurface, fontSize: 15, fontWeight: FontWeight.w600)),
          subtitle: Text(subtitle, style: TextStyle(color: onSurface.withValues(alpha: 0.55), fontSize: 12.5)),
          trailing: ChevronRightIcon(size: 18, color: onSurface.withValues(alpha: 0.4)),
          onTap: onTap,
        ),
        Divider(height: 1, indent: 56, endIndent: 18, color: theme.colorScheme.outlineVariant),
      ],
    );
  }
}


