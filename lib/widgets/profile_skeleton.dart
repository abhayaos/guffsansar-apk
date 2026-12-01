import 'package:material_ui/material_ui.dart';

import 'skeleton.dart';

/// Skeleton shaped like the real profile header: avatar (no cover),
/// Edit/Create buttons, identity, achievements, four stats, tabs, feed
/// controls and the empty state — so nothing jumps when data lands.
class ProfileSkeleton extends StatelessWidget {
  const ProfileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        // Avatar (no cover) + Edit / Create.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: Row(
            children: [
              const SkeletonBox(width: 72, height: 72, radius: 36),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: const [
                  SkeletonBox(width: 66, height: 34, radius: 17),
                  SizedBox(height: 10),
                  SkeletonBox(width: 86, height: 34, radius: 17),
                ],
              ),
            ],
          ),
        ),
        // Name + level badge.
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              SkeletonBox(width: 160, height: 19),
              SizedBox(width: 8),
              SkeletonBox(width: 18, height: 18, radius: 4),
            ],
          ),
        ),
        const SizedBox(height: 6),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: SkeletonBox(width: 104, height: 13),
        ),
        const SizedBox(height: 12),
        // Achievements.
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              SkeletonBox(width: 62, height: 26, radius: 13),
              SizedBox(width: 9),
              SkeletonBox(width: 110, height: 13),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // Four stats.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: const [
              _Stat(),
              _Divider(),
              _Stat(),
              _Divider(),
              _Stat(),
              _Divider(),
              _Stat(),
            ],
          ),
        ),
        const SizedBox(height: 18),
        // Tabs.
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              SkeletonBox(width: 44, height: 14),
              SizedBox(width: 18),
              SkeletonBox(width: 66, height: 14),
              SizedBox(width: 18),
              SkeletonBox(width: 40, height: 14),
              SizedBox(width: 18),
              SkeletonBox(width: 34, height: 14),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // Feed Options pill + "Showing all posts" row.
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: SkeletonBox(width: 118, height: 34, radius: 17),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: const [
                SkeletonBox(width: 18, height: 18, radius: 9),
                SizedBox(width: 10),
                SkeletonBox(width: 130, height: 13),
                Spacer(),
                SkeletonBox(width: 8, height: 14),
              ],
            ),
          ),
        ),
        const SizedBox(height: 36),
        // Empty-state placeholder.
        const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SkeletonBox(width: 46, height: 46, radius: 10),
              SizedBox(height: 14),
              SkeletonBox(width: 100, height: 15),
              SizedBox(height: 8),
              SkeletonBox(width: 190, height: 13),
              SizedBox(height: 18),
              SkeletonBox(width: 124, height: 36, radius: 18),
            ],
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat();

  @override
  Widget build(BuildContext context) => const Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SkeletonBox(width: 34, height: 15),
        SizedBox(height: 3),
        SkeletonBox(width: 56, height: 11),
      ],
    ),
  );
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 34, color: Theme.of(context).colorScheme.outlineVariant);
}
