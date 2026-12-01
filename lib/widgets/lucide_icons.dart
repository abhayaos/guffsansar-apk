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
