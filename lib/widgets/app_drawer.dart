import 'package:material_ui/material_ui.dart';

import '../pages/settings_page.dart';
import '../services/api_service.dart';
import '../util/app_theme.dart';
import '../util/logout.dart';
import 'lucide_icons.dart';

/// Left-hand navigation drawer, opened by the header's 3-line menu.
///
/// Slides in from the left and mirrors Reddit's drawer layout: a compact
/// identity block, a group of navigation rows, then labelled sections with
/// chevrons that fold each group away. Row text sizes are unchanged from the
/// original Guff drawer (14/12); only the structure is new.
///
/// Colors come from [Theme.of] so the drawer reads in light + dark.
class AppDrawer extends StatefulWidget {
  const AppDrawer({
    required this.selectedIndex,
    required this.onSelect,
    required this.onCommunity,
    super.key,
  });

  /// Currently visible tab Ã¢â‚¬â€ highlighted in the list.
  final int selectedIndex;

  /// Switches the shell to [index] after the drawer closes.
  final ValueChanged<int> onSelect;

  /// Opens a community's feed in the Home tab.
  final ValueChanged<String> onCommunity;

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  final List<String> _communities = [];

  /// Communities opened from this drawer this session (most-recent first).
  final List<String> _recentlyVisited = [];

  @override
  void initState() {
    super.initState();
    _loadCommunities();
  }

  /// Top communities (the API sorts by member count) Ã¢â‚¬â€ the drawer shows a
  /// few of them as "viral" shortcuts. Failure just leaves Custom Feeds.
  Future<void> _loadCommunities() async {
    try {
      final names = await ApiService.instance.fetchCommunities().timeout(
        const Duration(seconds: 3),
      );
      if (mounted) setState(() => _communities.addAll(names.take(5)));
    } catch (_) {
      /* offline: the section still renders its static row */
    }
  }

  /// Sections start open, like Reddit's drawer.
  final _open = <String, bool>{
    'guffPro': true,
    'resources': true,
    'communities': true,
    'about': true,
  };

  void _go(BuildContext context, int index) {
    Navigator.pop(context); // close the drawer first
    widget.onSelect(index);
  }

  /// Open a community feed, recording it as recently visited (this session).
  void _openCommunity(BuildContext context, String name) {
    _recentlyVisited
      ..remove(name)
      ..insert(0, name);
    Navigator.pop(context);
    widget.onCommunity(name);
  }

  void _toggle(String key) => setState(() => _open[key] = !(_open[key] ?? false));

  /// Informational rows get real feedback instead of being dead taps.
  void _info(BuildContext context, String title, String subtitle) {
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
                style: TextStyle(color: theme.colorScheme.onSurface, fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                style: TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.6), fontSize: 12, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(BuildContext context, String key, String title, List<Widget> children) {
    final expanded = _open[key] ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(title: title, expanded: expanded, onTap: () => _toggle(key)),
        if (expanded) ...children,
        const SizedBox(height: 6),
      ],
    );
  }

  Widget _infoRow(BuildContext context, {required Widget icon, required String label, String? subtitle}) {
    return _DrawerItem(
      icon: icon,
      label: label,
      subtitle: subtitle,
      onTap: () => _info(context, label, subtitle ?? 'Available on Guff Sansar.'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final onSurface = scheme.onSurface;
    final muted = onSurface.withValues(alpha: 0.6);
    final selectedIndex = widget.selectedIndex;

    Widget navIcon(IconData icon, int i, {double size = 24}) =>
        Icon(icon, color: selectedIndex == i ? AppTheme.accent : muted, size: size);

    return Drawer(
      backgroundColor: scheme.surface,
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Brand + profile-name/username header removed; go
                    // straight into navigation.
                    const SizedBox(height: 8),
                    const _Gap(),

                    // Main navigation Ã¢â‚¬â€ top group, no heading.
                    _DrawerItem(
                      icon: navIcon(Icons.home_outlined, 0),
                      label: 'Home',
                      selected: selectedIndex == 0,
                      onTap: () => _go(context, 0),
                    ),
                    // Reddit-style: Popular + Latest open Home (real Guff
                    // Sansar feed ordering is chosen on Home; no fake data).
                    _DrawerItem(
                      icon: navIcon(Icons.local_fire_department_outlined, 0),
                      label: 'Popular',
                      onTap: () => _go(context, 0),
                    ),
                    _DrawerItem(
                      icon: navIcon(Icons.schedule_outlined, 0),
                      label: 'Latest',
                      onTap: () => _go(context, 0),
                    ),
                    _DrawerItem(
                      icon: navIcon(Icons.add_circle_outline, 1),
                      label: 'Create',
                      selected: selectedIndex == 1,
                      onTap: () => _go(context, 1),
                    ),
                    _DrawerItem(
                      icon: navIcon(Icons.inbox_outlined, 2),
                      label: 'Inbox',
                      selected: selectedIndex == 2,
                      onTap: () => _go(context, 2),
                    ),
                    _DrawerItem(
                      icon: UserIcon(size: 24, color: selectedIndex == 3 ? AppTheme.accent : muted),
                      label: 'Profile',
                      selected: selectedIndex == 3,
                      onTap: () => _go(context, 3),
                    ),
                    _DrawerItem(
                      icon: Icon(Icons.settings_outlined, color: muted, size: 24),
                      label: 'Settings',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const SettingsPage()),
                      ),
                    ),

                    // Reddit's sections, renamed for Guff Sansar.
                    _section(context, 'guffPro', 'Guff Sansar Pro', [
                      _infoRow(
                        context,
                        icon: Icon(Icons.auto_awesome_outlined, color: muted, size: 24),
                        label: 'Try Guff Pro',
                        subtitle: 'Guff Sansar Pro',
                      ),
                    ]),
                    _section(context, 'resources', 'Resources', [
                      _infoRow(
                        context,
                        icon: Icon(Icons.workspace_premium_outlined, color: muted, size: 24),
                        label: 'Guff Premium',
                        subtitle: 'Ads-free browsing',
                      ),
                      _infoRow(
                        context,
                        icon: Icon(Icons.savings_outlined, color: muted, size: 24),
                        label: 'Earn',
                        subtitle: 'Earn on Guff',
                      ),
                      _infoRow(
                        context,
                        icon: Icon(Icons.campaign_outlined, color: muted, size: 24),
                        label: 'Guff Ads',
                        subtitle: 'Advertise on Guff',
                      ),
                    ]),
                    _section(context, 'communities', 'Your Communities', [
                      // Discover / start â€” real Guff Sansar community
                      // features surfaced as info rows (no fake data, no
                      // games); community names below come from the backend.
                      _infoRow(
                        context,
                        icon: Icon(Icons.explore_outlined, color: muted, size: 24),
                        label: 'Discover communities',
                        subtitle: 'Browse communities on Guff Sansar',
                      ),
                      _infoRow(
                        context,
                        icon: Icon(Icons.add_circle_outline, color: muted, size: 24),
                        label: 'Start community',
                        subtitle: 'Create a community on Guff Sansar',
                      ),
                      // Popular communities from `GET /api/communities`.
                      const Padding(
                        padding: EdgeInsets.fromLTRB(18, 8, 18, 2),
                        child: Text(
                          'Viral now',
                          style: TextStyle(color: AppTheme.accent, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ),
                      for (final name in _communities.take(4))
                        _DrawerItem(
                          icon: const Icon(Icons.local_fire_department, color: AppTheme.accent, size: 21),
                          label: 'r/$name',
                          onTap: () => _openCommunity(context, name),
                        ),
                      // Recently visited communities (this session).
                      if (_recentlyVisited.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.fromLTRB(18, 8, 18, 2),
                          child: Text(
                            'Recently visited',
                            style: TextStyle(color: AppTheme.accent, fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                        ),
                        for (final name in _recentlyVisited.take(4))
                          _DrawerItem(
                            icon: Icon(Icons.history, color: muted, size: 21),
                            label: 'r/$name',
                            onTap: () => _openCommunity(context, name),
                          ),
                      ],
                      _infoRow(
                        context,
                        icon: Icon(Icons.dynamic_feed_outlined, color: muted, size: 24),
                        label: 'Custom Feeds',
                      ),
                    ]),
                    const _Gap(),
                    _section(context, 'about', 'About', [
                      _infoRow(context, icon: Icon(Icons.gavel_outlined, color: muted, size: 24), label: 'Guff Rules'),
                      _infoRow(context, icon: Icon(Icons.privacy_tip_outlined, color: muted, size: 24), label: 'Privacy policy'),
                      _infoRow(context, icon: Icon(Icons.description_outlined, color: muted, size: 24), label: 'User agreement'),
                      _infoRow(context, icon: Icon(Icons.info_outline, color: muted, size: 24), label: 'Acknowledgements'),
                    ]),
                  ],
                ),
              ),
            ),
            const _Gap(),
            _DrawerItem(
              icon: const Icon(Icons.logout, color: Color(0xFFF4511E), size: 24),
              label: 'Log out',
              danger: true,
              onTap: () => confirmAndLogout(context),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}

/// Hairline between groups.
class _Gap extends StatelessWidget {
  const _Gap();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    child: Divider(height: 1, color: Theme.of(context).colorScheme.outlineVariant),
  );
}

/// Section title with Reddit-style chevron; tapping folds the group away.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.expanded, required this.onTap});

  final String title;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: theme.colorScheme.onSurface, fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
              AnimatedRotation(
                turns: expanded ? 0.25 : 0,
                duration: const Duration(milliseconds: 150),
                child: Icon(Icons.chevron_right, color: theme.colorScheme.onSurface.withValues(alpha: 0.55), size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One drawer row: icon + label (optional subtitle), with a tinted
/// background when selected. Text sizes match the original drawer.
class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.selected = false,
    this.danger = false,
  });

  final Widget icon;
  final String label;
  final String? subtitle;
  final bool selected;
  final bool danger;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurface.withValues(alpha: 0.6);
    final labelColor = danger
        ? const Color(0xFFF4511E)
        : selected
        ? scheme.onSurface
        : muted;

    return Material(
      color: selected && !danger ? scheme.surfaceContainerHighest : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(width: 24, height: 24, child: icon),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: labelColor, fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


