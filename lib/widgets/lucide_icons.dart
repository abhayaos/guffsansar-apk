import 'package:material_ui/material_ui.dart';

/// Draws an SVG-style stroke glyph (Lucide) at any [size].
///
/// [path] is authored in the 24×24 Lucide viewBox and scaled to fit, with
/// the source stroke settings: width 2, round caps and joins, no fill.
class StrokeIcon extends StatelessWidget {
  const StrokeIcon({
    required this.path,
    required this.size,
    required this.color,
    super.key,
  });

  final Path path;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: StrokeIconPainter(path, color),
    );
  }
}

class StrokeIconPainter extends CustomPainter {
  const StrokeIconPainter(this.path, this.color);

  final Path path;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.shortestSide / 24);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant StrokeIconPainter old) =>
      old.path != path || old.color != color;
}

/// Lucide `message-circle` — the feed's comment glyph.
class MessageCircleIcon extends StatelessWidget {
  const MessageCircleIcon({required this.size, required this.color, super.key});

  final double size;
  final Color color;

  static final Path path = Path()
    ..moveTo(2.992, 16.342)
    ..arcToPoint(
      const Offset(3.086, 17.509),
      radius: const Radius.circular(2),
      clockwise: true,
    )
    ..lineTo(2.021, 20.799)
    ..arcToPoint(
      const Offset(3.257, 21.967),
      radius: const Radius.circular(1),
      clockwise: false,
    )
    ..lineTo(6.670, 20.969)
    ..arcToPoint(
      const Offset(7.769, 21.061),
      radius: const Radius.circular(2),
      clockwise: true,
    )
    ..arcToPoint(
      const Offset(2.992, 16.342),
      radius: const Radius.circular(10),
      largeArc: true,
      clockwise: false,
    )
    ..close();

  @override
  Widget build(BuildContext context) =>
      StrokeIcon(path: path, size: size, color: color);
}

/// Lucide `arrow-up` — the upvote glyph.
class ArrowUpIcon extends StatelessWidget {
  const ArrowUpIcon({required this.size, required this.color, super.key});

  final double size;
  final Color color;

  static final Path path = Path()
    ..moveTo(5, 12)
    ..lineTo(12, 5)
    ..lineTo(19, 12)
    ..moveTo(12, 19)
    ..lineTo(12, 5);

  @override
  Widget build(BuildContext context) =>
      StrokeIcon(path: path, size: size, color: color);
}

/// Lucide `arrow-down` — the downvote glyph.
class ArrowDownIcon extends StatelessWidget {
  const ArrowDownIcon({required this.size, required this.color, super.key});

  final double size;
  final Color color;

  static final Path path = Path()
    ..moveTo(12, 5)
    ..lineTo(12, 19)
    ..moveTo(19, 12)
    ..lineTo(12, 19)
    ..lineTo(5, 12);

  @override
  Widget build(BuildContext context) =>
      StrokeIcon(path: path, size: size, color: color);
}

/// Lucide `user` — the profile glyph (shoulders + head).
class UserIcon extends StatelessWidget {
  const UserIcon({required this.size, required this.color, super.key});

  final double size;
  final Color color;

  static final Path path = Path()
    // Shoulders: M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2
    ..moveTo(19, 21)
    ..lineTo(19, 19)
    ..arcToPoint(
      const Offset(15, 15),
      radius: const Radius.circular(4),
      clockwise: false,
    )
    ..lineTo(9, 15)
    ..arcToPoint(
      const Offset(5, 19),
      radius: const Radius.circular(4),
      clockwise: false,
    )
    ..lineTo(5, 21)
    // Head: <circle cx="12" cy="7" r="4"/>
    ..addOval(const Rect.fromLTWH(8, 3, 8, 8));

  @override
  Widget build(BuildContext context) =>
      StrokeIcon(path: path, size: size, color: color);
}

/// Lucide `chevron-right`.
class ChevronRightIcon extends StatelessWidget {
  const ChevronRightIcon({required this.size, required this.color, super.key});

  final double size;
  final Color color;

  static final Path path = Path()
    ..moveTo(9, 18)
    ..lineTo(15, 12)
    ..lineTo(9, 6);

  @override
  Widget build(BuildContext context) => StrokeIcon(path: path, size: size, color: color);
}

/// Lucide `bell`.
class BellIcon extends StatelessWidget {
  const BellIcon({required this.size, required this.color, super.key});

  final double size;
  final Color color;

  static final Path path = Path()
    ..moveTo(6, 8)
    ..arcToPoint(const Offset(18, 8), radius: const Radius.circular(6))
    ..lineTo(18, 13)
    ..arcToPoint(const Offset(19, 14), radius: const Radius.circular(1))
    ..lineTo(20, 14)
    ..lineTo(4, 14)
    ..lineTo(5, 13)
    ..arcToPoint(const Offset(6, 12), radius: const Radius.circular(1))
    ..close()
    ..moveTo(10, 18)
    ..arcToPoint(const Offset(14, 18), radius: const Radius.circular(2));

  @override
  Widget build(BuildContext context) => StrokeIcon(path: path, size: size, color: color);
}

/// Lucide `eye-off`.
class EyeOffIcon extends StatelessWidget {
  const EyeOffIcon({required this.size, required this.color, super.key});

  final double size;
  final Color color;

  static final Path path = Path()
    ..moveTo(2, 2)
    ..lineTo(22, 22)
    ..moveTo(6.7, 6.7)
    ..arcToPoint(const Offset(4, 10), radius: const Radius.circular(9.9))
    ..moveTo(9.9, 4.2)
    ..arcToPoint(const Offset(12, 4), radius: const Radius.circular(10))
    ..moveTo(14.1, 4.2)
    ..arcToPoint(const Offset(20, 10), radius: const Radius.circular(9.9))
    ..moveTo(10.7, 10.7)
    ..arcToPoint(const Offset(9, 12), radius: const Radius.circular(2))
    ..moveTo(14.1, 14.1)
    ..arcToPoint(const Offset(10.7, 10.7), radius: const Radius.circular(2))
    ..moveTo(17.3, 17.3)
    ..arcToPoint(const Offset(12, 20), radius: const Radius.circular(10))
    ..moveTo(9.9, 19.8)
    ..arcToPoint(const Offset(4, 14), radius: const Radius.circular(9.9));

  @override
  Widget build(BuildContext context) => StrokeIcon(path: path, size: size, color: color);
}

/// Lucide `list`.
class ListIcon extends StatelessWidget {
  const ListIcon({required this.size, required this.color, super.key});

  final double size;
  final Color color;

  static final Path path = Path()
    ..moveTo(3, 6)
    ..lineTo(3.01, 6)
    ..moveTo(8, 6)
    ..lineTo(21, 6)
    ..moveTo(3, 12)
    ..lineTo(3.01, 12)
    ..moveTo(8, 12)
    ..lineTo(21, 12)
    ..moveTo(3, 18)
    ..lineTo(3.01, 18)
    ..moveTo(8, 18)
    ..lineTo(21, 18);

  @override
  Widget build(BuildContext context) => StrokeIcon(path: path, size: size, color: color);
}

/// Lucide `shield`.
class ShieldIcon extends StatelessWidget {
  const ShieldIcon({required this.size, required this.color, super.key});

  final double size;
  final Color color;

  static final Path path = Path()
    ..moveTo(12, 22)
    ..lineTo(12, 22)
    ..moveTo(20, 13)
    ..lineTo(20, 5)
    ..arcToPoint(const Offset(18, 3), radius: const Radius.circular(2))
    ..lineTo(12, 2)
    ..lineTo(6, 3)
    ..arcToPoint(const Offset(4, 5), radius: const Radius.circular(2))
    ..lineTo(4, 13)
    ..cubicTo(4, 17.4, 7.8, 20.4, 12, 22)
    ..cubicTo(16.2, 20.4, 20, 17.4, 20, 13)
    ..close();

  @override
  Widget build(BuildContext context) => StrokeIcon(path: path, size: size, color: color);
}

/// Lucide `lock`.
class LockIcon extends StatelessWidget {
  const LockIcon({required this.size, required this.color, super.key});

  final double size;
  final Color color;

  static final Path path = Path()
    ..addRRect(RRect.fromLTRBR(4, 11, 20, 21, const Radius.circular(2)))
    ..moveTo(8, 11)
    ..lineTo(8, 7)
    ..arcToPoint(const Offset(16, 7), radius: const Radius.circular(4))
    ..lineTo(16, 11);

  @override
  Widget build(BuildContext context) => StrokeIcon(path: path, size: size, color: color);
}

/// Lucide `help-circle`.
class HelpCircleIcon extends StatelessWidget {
  const HelpCircleIcon({required this.size, required this.color, super.key});

  final double size;
  final Color color;

  static final Path path = Path()
    ..addOval(const Rect.fromLTWH(2, 2, 20, 20))
    ..moveTo(9, 9)
    ..arcToPoint(const Offset(12, 8), radius: const Radius.circular(1))
    ..arcToPoint(const Offset(10, 11), radius: const Radius.circular(2))
    ..lineTo(10, 12)
    ..arcToPoint(const Offset(12, 14), radius: const Radius.circular(1))
    ..moveTo(12, 17)
    ..lineTo(12.01, 17);

  @override
  Widget build(BuildContext context) => StrokeIcon(path: path, size: size, color: color);
}

/// Lucide `info`.
class InfoIcon extends StatelessWidget {
  const InfoIcon({required this.size, required this.color, super.key});

  final double size;
  final Color color;

  static final Path path = Path()
    ..addOval(const Rect.fromLTWH(2, 2, 20, 20))
    ..moveTo(12, 11)
    ..lineTo(12, 16)
    ..moveTo(12, 8)
    ..lineTo(12.01, 8);

  @override
  Widget build(BuildContext context) => StrokeIcon(path: path, size: size, color: color);
}

/// Lucide `save`.
class SaveIcon extends StatelessWidget {
  const SaveIcon({required this.size, required this.color, super.key});

  final double size;
  final Color color;

  static final Path path = Path()
    ..moveTo(5, 21)
    ..lineTo(19, 21)
    ..arcToPoint(const Offset(21, 19), radius: const Radius.circular(2))
    ..lineTo(21, 5)
    ..lineTo(15, 3)
    ..lineTo(9, 3)
    ..lineTo(5, 5)
    ..arcToPoint(const Offset(3, 7), radius: const Radius.circular(2))
    ..lineTo(3, 19)
    ..arcToPoint(const Offset(5, 21), radius: const Radius.circular(2))
    ..close()
    ..moveTo(17, 21)
    ..lineTo(17, 13)
    ..lineTo(7, 13)
    ..lineTo(7, 21)
    ..moveTo(7, 3)
    ..lineTo(7, 8)
    ..lineTo(15, 8)
    ..lineTo(15, 3);

  @override
  Widget build(BuildContext context) => StrokeIcon(path: path, size: size, color: color);
}

/// Lucide `check`.
class CheckIcon extends StatelessWidget {
  const CheckIcon({required this.size, required this.color, super.key});

  final double size;
  final Color color;

  static final Path path = Path()
    ..moveTo(20, 6)
    ..lineTo(9, 17)
    ..lineTo(4, 12);

  @override
  Widget build(BuildContext context) => StrokeIcon(path: path, size: size, color: color);
}
