import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import 'nav_icons.dart';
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
                  : NavSvgIcon(
                      svg: _navSvg(i),
                      size: 26,
                      color: i == selectedIndex ? activeColor : inactiveColor,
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

/// Which SVG for nav slot [i]: Home=house, Create=plus, Inbox=bell,
/// You/Profile=person-outline-rounded (non-logged) / avatar (logged).
String _navSvg(int i) => switch (i) {
      1 => kCreateSvg,
      2 => kBellSvg,
      3 => kPersonSvg,
      _ => kHomeSvg,
    };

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
            // Instagram-style active: rounded-square background that
            // animates in on tap; icon stays theme-matched (and the rounded
            // bg + active color together "fill" it). Flip `_activeBg` to
            // `color` + invert icon color for a solid filled chip instead.
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: active ? color.withValues(alpha: 0.14) : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: icon,
            ),
            const SizedBox(height: 3),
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


