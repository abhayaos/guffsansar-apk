import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import 'user_avatar.dart';

/// Bottom navigation: Home / Create / Inbox / You (Profile when signed out).
///
/// Colors come from [Theme.of] so the bar reads in light + dark.
class BottomNavBar extends StatelessWidget {
  const BottomNavBar({
    required this.selectedIndex,
    required this.onTap,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int> onTap;

  static const _icons = [
    Icons.home,
    Icons.add,
    Icons.notifications_none,
    Icons.person,
  ];

  @override
  Widget build(BuildContext context) {
    final user = ApiService.instance.user;
    final rawName = (user?['name'] as String?)?.trim() ?? '';
    final name = rawName.isNotEmpty ? rawName : 'Guff User';
    final signedIn = user != null;
    final labels = ['Home', 'Create', 'Inbox', signedIn ? 'You' : 'Profile'];

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final activeColor = scheme.onSurface;
    final inactiveColor = scheme.onSurface.withValues(alpha: 0.55);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        border: Border(top: BorderSide(color: scheme.outlineVariant, width: 1)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            NavItem(
              icon: i == 3 && signedIn
                  ? _AvatarIcon(name: name, active: i == selectedIndex, ringColor: activeColor)
                  : Icon(
                      _icons[i],
                      color: i == selectedIndex ? activeColor : inactiveColor,
                      size: 28,
                    ),
              label: labels[i],
              active: i == selectedIndex,
              activeColor: activeColor,
              inactiveColor: inactiveColor,
              onTap: () => onTap(i),
            ),
        ],
      ),
    );
  }
}

/// Initial avatar with a ring when the tab is selected.
class _AvatarIcon extends StatelessWidget {
  const _AvatarIcon({required this.name, required this.active, required this.ringColor});

  final String name;
  final bool active;
  final Color ringColor;

  @override
  Widget build(BuildContext context) {
    final avatar = UserAvatar(name: name, size: 28, background: Colors.white);
    if (!active) return avatar;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: ringColor, width: 1.5),
      ),
      child: avatar,
    );
  }
}

class NavItem extends StatelessWidget {
  const NavItem({
    required this.icon,
    required this.label,
    this.active = false,
    this.activeColor,
    this.inactiveColor,
    this.onTap,
    super.key,
  });

  final Widget icon;
  final String label;
  final bool active;
  final Color? activeColor;
  final Color? inactiveColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = active
        ? (activeColor ?? scheme.onSurface)
        : (inactiveColor ?? scheme.onSurface.withValues(alpha: 0.55));
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(height: 5),
            Text(
              label,
              style: TextStyle(color: color, fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
