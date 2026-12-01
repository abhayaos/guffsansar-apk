import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// One shared ticker for every skeleton box on screen. A feed used to start
/// ~60 independent animation controllers, which made reloads stutter; now
/// there is a single clock, throttled to ~20 fps, for the whole app.
class _ShimmerClock {
  static const duration = 1100;
  static final ValueNotifier<double> value = ValueNotifier<double>(0);

  static Timer? _timer;
  static int _users = 0;
  static int _started = 0;

  static void acquire() {
    _users++;
    if (_timer != null && _timer!.isActive) return;
    _started = DateTime.now().millisecondsSinceEpoch;
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      final elapsed = DateTime.now().millisecondsSinceEpoch - _started;
      value.value = (elapsed % duration) / duration;
    });
  }

  static void release() {
    if (_users > 0) _users--;
    if (_users == 0) {
      _timer?.cancel();
      _timer = null;
    }
  }
}

/// Shimmering placeholder block. All instances listen to one shared clock,
/// so any number of skeletons costs one ticker instead of one per box.
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({this.width, this.height = 14, this.radius = 7, super.key});

  final double? width;
  final double height;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox> {
  @override
  void initState() {
    super.initState();
    _ShimmerClock.acquire();
  }

  @override
  void dispose() {
    _ShimmerClock.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Light + dark skeleton palettes: a soft base with a brighter shimmer.
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = dark ? const Color(0xFF1E2530) : const Color(0xFFE4E8EE);
    final glow = dark ? const Color(0xFF2E3947) : const Color(0xFFF4F6F9);
    return RepaintBoundary(
      child: ValueListenableBuilder<double>(
        valueListenable: _ShimmerClock.value,
        builder: (context, t, _) => Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [base, glow, base],
              stops: [
                (t - 0.35).clamp(0.0, 1.0).toDouble(),
                t,
                (t + 0.35).clamp(0.0, 1.0).toDouble(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
