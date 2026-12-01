import 'package:material_ui/material_ui.dart';

import 'skeleton.dart';

/// Placeholder shaped exactly like a [ConfessionCard] — community row,
/// title, body lines and the pill actions — so nothing jumps when real
/// posts land.
class SkeletonPostCard extends StatelessWidget {
  const SkeletonPostCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Community row.
          Row(
            children: [
              const SkeletonBox(width: 30, height: 30, radius: 15),
              const SizedBox(width: 9),
              const SkeletonBox(width: 118, height: 13),
              const SizedBox(width: 8),
              const SkeletonBox(width: 34, height: 11),
              const Spacer(),
              const SkeletonBox(width: 17, height: 13, radius: 4),
            ],
          ),
          const SizedBox(height: 11),
          // Title.
          const SkeletonBox(width: 250, height: 15),
          const SizedBox(height: 7),
          const SkeletonBox(width: 190, height: 15),
          const SizedBox(height: 11),
          // Body.
          const SkeletonBox(height: 13),
          const SizedBox(height: 7),
          const SkeletonBox(height: 13),
          const SizedBox(height: 7),
          const SkeletonBox(width: 210, height: 13),
          const SizedBox(height: 14),
          // Pill + circle actions.
          const Row(
            children: [
              SkeletonBox(width: 104, height: 30, radius: 15),
              SizedBox(width: 10),
              SkeletonBox(width: 34, height: 34, radius: 17),
              SizedBox(width: 7),
              SkeletonBox(width: 26, height: 12),
              Spacer(),
              SkeletonBox(width: 34, height: 34, radius: 17),
            ],
          ),
        ],
      ),
    );
  }
}

/// A full column of skeleton posts — fills the feed from the search bar all
/// the way down so reloads look like content, not an empty spinner.
class SkeletonFeed extends StatelessWidget {
  const SkeletonFeed({this.count = 6, super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(top: 6, bottom: 16),
      children: [for (var i = 0; i < count; i++) const SkeletonPostCard()],
    );
  }
}
