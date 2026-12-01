import 'package:material_ui/material_ui.dart';

import '../models/confession.dart';
import '../util/app_theme.dart';
import '../util/timeago.dart';
import 'lucide_icons.dart';
import 'user_avatar.dart';

/// One feed post, styled flat against the page like the web feed — no card
/// box. Shows where it lives (r/community) with the poster's initial avatar,
/// then title, a clipped body, and working Reddit-style actions.
///
/// Colors come from [Theme.of] so the card reads in light + dark.
class ConfessionCard extends StatelessWidget {
  const ConfessionCard({
    required this.post,
    this.onTap,
    this.onVote,
    this.onComment,
    this.onShare,
    super.key,
  });

  final Confession post;
  final VoidCallback? onTap;
  final ValueChanged<int>? onVote;
  final VoidCallback? onComment;
  final VoidCallback? onShare;

  /// Where the post lives. The feed never shows the full poster name.
  String get _community => post.communityName.trim().isEmpty
      ? 'guffsansar'
      : post.communityName.trim();

  @override
  Widget build(BuildContext context) {
    final body = post.text.trim();
    final title = post.title?.trim() ?? '';

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final onSurface = scheme.onSurface;
    final muted = onSurface.withValues(alpha: 0.6);
    final outline = scheme.outline;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Post avatar: circle with the poster's capital initial.
            Row(
              children: [
                UserAvatar(name: post.anonymousName, size: 30),
                const SizedBox(width: 9),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          'r/$_community',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: onSurface, fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        timeAgo(post.createdAt),
                        style: TextStyle(color: muted, fontSize: 11),
                      ),
                      if (post.feedReason != null) ...[
                        const SizedBox(width: 6),
                        _ReasonBadge(reason: post.feedReason!),
                      ],
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: onShare,
                  child: Tooltip(
                    message: 'More',
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: Icon(Icons.more_vert, color: muted, size: 17),
                    ),
                  ),
                ),
              ],
            ),
            // Title.
            if (title.isNotEmpty) ...[
              const SizedBox(height: 9),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: onSurface, fontSize: 15, fontWeight: FontWeight.w700, height: 1.32),
              ),
            ],
            // Body.
            if (body.isNotEmpty) ...[
              const SizedBox(height: 7),
              Text(
                body,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: muted, fontSize: 13, height: 1.45),
              ),
            ],
            const SizedBox(height: 12),
            // Working actions — taps are handled here, not by the card.
            Row(
              children: [
                _VotePill(post: post, onVote: onVote, outline: outline, muted: muted),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: onComment,
                  child: Tooltip(
                    message: 'Comments',
                    child: _CircleIcon(
                      borderColor: outline,
                      child: MessageCircleIcon(size: 16, color: onSurface),
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                GestureDetector(
                  onTap: onComment,
                  child: Text(
                    '${post.comments.length}',
                    style: TextStyle(color: onSurface, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: onShare,
                  child: Tooltip(
                    message: 'Share',
                    child: _CircleIcon(
                      borderColor: outline,
                      child: Icon(Icons.ios_share, color: muted, size: 16),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Small badge exposing the ranked-feed mix:
/// `"popular" | "rising" | "discovery"`.
class _ReasonBadge extends StatelessWidget {
  const _ReasonBadge({required this.reason});

  final FeedReason reason;

  @override
  Widget build(BuildContext context) {
    const color = AppTheme.accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 0.8),
      ),
      child: Text(
        reason.label,
        style: const TextStyle(color: color, fontSize: 9.5, fontWeight: FontWeight.w700, letterSpacing: 0.3),
      ),
    );
  }
}

/// Round outlined icon button — the comment and share actions.
class _CircleIcon extends StatelessWidget {
  const _CircleIcon({required this.child, required this.borderColor});

  final Widget child;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: 1.5),
      ),
      child: child,
    );
  }
}

/// Shared outlined pill chrome for the vote row.
class _Pill extends StatelessWidget {
  const _Pill({required this.child, this.borderColor = const Color(0xFF3D4654)});

  final Widget child;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor, width: 1.5),
      ),
      child: child,
    );
  }
}

/// `▲ count | ▼` pill — Reddit's vote control. Either arrow is tappable.
class _VotePill extends StatelessWidget {
  const _VotePill({required this.post, required this.onVote, required this.outline, required this.muted});

  final Confession post;
  final ValueChanged<int>? onVote;
  final Color outline;
  final Color muted;

  static const _up = AppTheme.accent;
  static const _down = Color(0xFF7193FF);

  @override
  Widget build(BuildContext context) {
    final upColor = post.liked ? _up : muted;
    final downColor = post.disliked ? _down : muted;
    final countColor = post.liked ? _up : (post.disliked ? _down : muted);
    final borderColor = post.liked ? _up : (post.disliked ? _down : outline);

    return _Pill(
      borderColor: borderColor,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onVote?.call(1),
            child: Tooltip(
              message: 'Upvote',
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: ArrowUpIcon(size: 16, color: upColor),
              ),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            '${post.likes}',
            style: TextStyle(color: countColor, fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 9),
          Container(width: 1, height: 14, color: outline),
          const SizedBox(width: 9),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onVote?.call(-1),
            child: Tooltip(
              message: 'Downvote',
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: ArrowDownIcon(size: 16, color: downColor),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
