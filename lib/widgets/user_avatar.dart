import 'package:material_ui/material_ui.dart';

/// First visible character of [name], uppercased — used by the white
/// initial-avatars on posts, in the drawer and on the profile.
String initialFromName(String name) {
  for (final unit in name.trim().runes) {
    final char = String.fromCharCode(unit);
    if (char.trim().isNotEmpty) return char.toUpperCase();
  }
  return 'G';
}

/// White circle with the user's capital initial — the app's answer to a
/// photo avatar. No emoji, no image asset needed.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    required this.name,
    this.size = 32,
    this.background = Colors.white,
    this.foreground = const Color(0xFF111418),
    super.key,
  });

  final String name;
  final double size;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: background,
        border: Border.all(color: const Color(0xFFE5E7EB), width: 1),
      ),
      child: Text(
        initialFromName(name),
        style: TextStyle(
          color: foreground,
          fontSize: size * 0.45,
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
    );
  }
}
