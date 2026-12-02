import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/confession.dart';
import '../services/api_service.dart';
import '../util/app_theme.dart';
import '../util/bold_text.dart';
import '../util/timeago.dart';
import '../widgets/lucide_icons.dart';
import '../widgets/user_avatar.dart';

/// Full confession view: content, vote bar, comments and the composer.
class ConfessionDetailPage extends StatefulWidget {
  const ConfessionDetailPage({required this.post, this.onSearch, super.key});

  /// Feed copy — shown immediately while the fresh one loads.
  final Confession post;

  /// Optional link back to the Home search field.
  final VoidCallback? onSearch;

  @override
  State<ConfessionDetailPage> createState() => _ConfessionDetailPageState();
}

class _ConfessionDetailPageState extends State<ConfessionDetailPage> {
  late Confession _post;
  final TextEditingController _comment = TextEditingController();
  final FocusNode _commentFocus = FocusNode();
  bool _sending = false;
  bool _showEmoji = false;
  int _commentSort = 0; // 0 = best, 1 = new
  bool _joined = false;
  bool _joining = false;

  static TextStyle _bodyStyle(Color color) => TextStyle(
    color: color,
    fontSize: 14,
    height: 1.5,
  );

  String get _community {
    final name = _post.communityName.trim();
    return name.isEmpty ? 'guffsansar' : name;
  }

  @override
  void initState() {
    super.initState();
    _post = widget.post;
    // Paint the cached copy first, then refresh after the frame. This keeps
    // the open transition smooth instead of swapping content mid-animation.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refresh();
      _loadMembership();
    });
  }

  @override
  void dispose() {
    _commentFocus.unfocus();
    _commentFocus.dispose();
    _comment.dispose();
    super.dispose();
  }

  /// Re-fetches so view count and comments are current. Keeps the feed copy
  /// when the network hiccups — and skips the rebuild entirely when the data
  /// is unchanged.
  Future<void> _refresh() async {
    try {
      final fresh = await ApiService.instance.fetchConfession(_post.linkId);
      if (!mounted) return;
      final unchanged =
          fresh.title == _post.title &&
          fresh.text == _post.text &&
          fresh.comments.length == _post.comments.length &&
          fresh.views == _post.views &&
          fresh.likes == _post.likes &&
          fresh.liked == _post.liked &&
          fresh.disliked == _post.disliked &&
          fresh.mine == _post.mine;
      if (unchanged) return;
      setState(() {
        _post = fresh;
        _syncFeedCopy();
      });
    } catch (_) {
      /* stale copy is still readable */
    }
  }

  /// The feed card and the detail page share the same post object. Keep the
  /// viewer's vote in sync so going back shows the liked state immediately.
  void _syncFeedCopy() {
    widget.post.liked = _post.liked;
    widget.post.disliked = _post.disliked;
    widget.post.likes = _post.likes;
    widget.post.views = _post.views;
    widget.post.comments = _post.comments;
  }

  /// Reads the real membership flag from the community API so the button
  /// reflects the signed-in user, not a local guess.
  Future<void> _loadMembership() async {
    if (!ApiService.instance.isLoggedIn) return;
    try {
      final joined = await ApiService.instance
          .isMemberOfCommunity(_community)
          .timeout(const Duration(seconds: 3));
      if (mounted) setState(() => _joined = joined);
    } catch (_) {
      /* keep the default Join label when offline */
    }
  }

  /// Joins on first tap; tapping again leaves, with the server as source of
  /// truth for the final label.
  Future<void> _toggleJoin() async {
    if (!ApiService.instance.isLoggedIn) {
      _snack('Log in to join.');
      return;
    }
    if (_joining) return;
    final join = !_joined;
    setState(() => _joining = true);
    try {
      final joined = await ApiService.instance
          .setCommunityMembership(_community, join: join)
          .timeout(const Duration(seconds: 3));
      if (!mounted) return;
      setState(() {
        _joined = joined;
        _joining = false;
      });
      _snack(joined ? 'Joined r/$_community' : 'Left r/$_community');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _joining = false);
      _snack(e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _joining = false);
      _snack("Can't reach the server. Check your connection.");
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.surface,
          content: Text(
            message,
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 13),
          ),
        ),
      );
  }

  /// Up / down vote with optimistic UI. Re-tapping the active side clears it
  /// (same set semantics the backend implements).
  Future<void> _vote(int side) async {
    if (!ApiService.instance.isLoggedIn) {
      _snack('Log in to like or dislike.');
      return;
    }

    final wasLiked = _post.liked;
    final wasDisliked = _post.disliked;
    final value = (side == 1 && wasLiked) || (side == -1 && wasDisliked)
        ? 0
        : side;

    int score(bool liked, bool disliked) =>
        (liked ? 1 : 0) - (disliked ? 1 : 0);
    final nextLiked = value == 1;
    final nextDisliked = value == -1;
    final delta = score(nextLiked, nextDisliked) - score(wasLiked, wasDisliked);

    setState(() {
      _post.liked = nextLiked;
      _post.disliked = nextDisliked;
      _post.likes += delta;
      _syncFeedCopy();
    });

    try {
      final res = await ApiService.instance.voteConfession(_post.linkId, value);
      if (!mounted) return;
      setState(() {
        _post.liked = res.liked;
        _post.disliked = res.disliked;
        _post.likes = res.likes;
        _syncFeedCopy();
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _post.liked = wasLiked;
        _post.disliked = wasDisliked;
        _post.likes -= delta;
        _syncFeedCopy();
      });
      _snack(e.message);
    }
  }

  Future<void> _send() async {
    final text = _comment.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final updated = await ApiService.instance.addComment(_post.linkId, text);
      if (!mounted) return;
      _comment.clear();
      if (updated == null) {
        _snack('Comment queued — it will appear shortly.');
      } else {
        setState(() {
          _post = updated;
          _syncFeedCopy();
        });
      }
    } on ApiException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// Drops the emoji at the caret (or appends it when the field has never
  /// been focused) and keeps the caret behind it.
  void _insertEmoji(String emoji) {
    final text = _comment.text;
    final selection = _comment.selection;
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid && selection.end > start
        ? selection.end
        : start;
    _comment.value = TextEditingValue(
      text: text.replaceRange(start, end, emoji),
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
  }

  Future<void> _share() async {
    final link = 'https://guffsansar.com/confession/${_post.linkId}';
    await Clipboard.setData(ClipboardData(text: link));
    _snack('Link copied.');
  }

  Future<void> _copyText() async {
    final title = _post.title?.trim() ?? '';
    final body = _post.text.trim();
    final text = title.isEmpty ? body : '$title\n\n$body';
    await Clipboard.setData(ClipboardData(text: text));
    _snack('Post text copied.');
  }

  void _sortComments() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                'Best',
                style: TextStyle(color: Theme.of(ctx).colorScheme.onSurface, fontSize: 14),
              ),
              trailing: _commentSort == 0
                  ? const Icon(Icons.check, color: AppTheme.accent)
                  : null,
              onTap: () {
                setState(() => _commentSort = 0);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              title: Text(
                'Newest first',
                style: TextStyle(color: Theme.of(ctx).colorScheme.onSurface, fontSize: 14),
              ),
              trailing: _commentSort == 1
                  ? const Icon(Icons.check, color: AppTheme.accent)
                  : null,
              onTap: () {
                setState(() => _commentSort = 1);
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _more() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        final onSurface = Theme.of(ctx).colorScheme.onSurface;
        final muted = onSurface.withValues(alpha: 0.6);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.link, color: muted),
                title: Text('Copy link', style: TextStyle(color: onSurface, fontSize: 14)),
                onTap: () {
                  Navigator.pop(ctx);
                  _share();
                },
              ),
              ListTile(
                leading: Icon(Icons.content_copy, color: muted),
                title: Text('Copy text', style: TextStyle(color: onSurface, fontSize: 14)),
                onTap: () {
                  Navigator.pop(ctx);
                  _copyText();
                },
              ),
              ListTile(
                leading: Icon(Icons.sort, color: muted),
                title: Text('Sort comments', style: TextStyle(color: onSurface, fontSize: 14)),
                onTap: () {
                  Navigator.pop(ctx);
                  _sortComments();
                },
              ),
              ListTile(
                leading: Icon(Icons.flag_outlined, color: muted),
                title: Text('Report post', style: TextStyle(color: onSurface, fontSize: 14)),
                onTap: () {
                  Navigator.pop(ctx);
                  _snack('Thanks — our moderators will take a look.');
                },
              ),
            ],
          ),
        );
      },
    );
  }

  /// Opens a dedicated full-screen editor so long comments are comfortable
  /// to type. The draft travels back when the page is closed without posting.
  Future<void> _openFullComposer() async {
    final result = await Navigator.of(context).push<_FullCommentResult>(
      MaterialPageRoute<_FullCommentResult>(
        fullscreenDialog: true,
        builder: (_) => _FullCommentPage(
          post: _post,
          initial: _comment.text,
          onSend: (text) async {
            _comment.text = text;
            await _send();
          },
        ),
      ),
    );
    if (result != null && !result.sent && mounted) {
      setState(() => _comment.text = result.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(
              onClose: () => Navigator.of(context).maybePop(),
              onSearch:
                  widget.onSearch ??
                  () => _snack('Use the search bar on Home.'),
              onSort: _sortComments,
              onMore: _more,
            ),
            Container(
              height: 1,
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
            Expanded(child: _buildContent()),
            if (_showEmoji) _EmojiPicker(onPick: _insertEmoji),
            _Composer(
              controller: _comment,
              focusNode: _commentFocus,
              onFullScreen: _openFullComposer,
              sending: _sending,
              showEmoji: _showEmoji,
              onToggleEmoji: () => setState(() => _showEmoji = !_showEmoji),
              onFieldTap: _openFullComposer,
              onSend: _send,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    final scheme = Theme.of(context).colorScheme;
    // Sort once per rebuild; the list itself is never mutated.
    final comments = List<Comment>.from(_post.comments);
    if (_commentSort == 0) {
      comments.sort((a, b) => b.likes.compareTo(a.likes));
    } else {
      comments.sort(
        (a, b) => (b.createdAt?.millisecondsSinceEpoch ?? 0).compareTo(
          a.createdAt?.millisecondsSinceEpoch ?? 0,
        ),
      );
    }

    return RefreshIndicator(
      color: AppTheme.accent,
      backgroundColor: Theme.of(context).colorScheme.surface,
      // In-app reload of this post (same as the refresh button in the bar).
      onRefresh: () => _refresh(),
      child: RepaintBoundary(
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          children: [
          // Community row: r/ logo, community + poster/time, Join pill.
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.accent,
                ),
                child: const Text(
                  'r',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'r/$_community',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        UserAvatar(name: _post.anonymousName, size: 16),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'u/${_post.anonymousName} · ${timeAgo(_post.createdAt)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppTheme.gray,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _joining ? null : _toggleJoin,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _joined ? scheme.surfaceContainerHighest : scheme.onSurface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _joined ? scheme.outline : Colors.transparent,
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_joining)
                        const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppTheme.accent,
                          ),
                        )
                      else if (_joined)
                        const Icon(
                          Icons.check,
                          color: AppTheme.accent,
                          size: 14,
                        ),
                      if (!_joining) const SizedBox(width: 5),
                      Text(
                        _joined ? 'Joined' : 'Join',
                        style: TextStyle(
                          color: _joined ? scheme.onSurface : scheme.surface,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          // Title.
          if (_post.title != null && _post.title!.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              _post.title!.trim(),
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 19,
                fontWeight: FontWeight.w700,
                height: 1.3,
              ),
            ),
          ],
          // Body with inline **bold**.
          if (_post.text.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text.rich(
              boldText(_post.text.trim(), _bodyStyle(Theme.of(context).colorScheme.onSurface)),
            ),
          ],
          // Tags.
          if (_post.tags.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final tag in _post.tags)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Text(
                      '#${tag.toLowerCase()}',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          _VoteBar(
            post: _post,
            onLike: () => _vote(1),
            onDislike: () => _vote(-1),
            onComments: () => _commentFocus.requestFocus(),
            onRefresh: () => _refresh(),
            onShare: _share,
          ),
          const SizedBox(height: 18),
          Container(height: 8, color: scheme.surfaceContainerHighest),
          const SizedBox(height: 16),
          if (comments.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: Text(
                  'No comments yet — say something nice',
                  style: TextStyle(color: Color(0xFF6B7280), fontSize: 13),
                ),
              ),
            )
          else
            for (final c in comments)
              _CommentTile(comment: c, onMore: () => _snack('Comment options')),
        ],
        ),
      ),
    );
  }
}

/// Close + search / sort / more actions, like the post view.
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.onClose,
    required this.onSearch,
    required this.onSort,
    required this.onMore,
  });

  final VoidCallback onClose;
  final VoidCallback onSearch;
  final VoidCallback onSort;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final onSurface = scheme.onSurface;
    final muted = onSurface.withValues(alpha: 0.6);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 10, 6),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Close',
            onPressed: onClose,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            icon: Icon(Icons.close, color: onSurface, size: 25),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Search',
            onPressed: onSearch,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 38, minHeight: 40),
            icon: Icon(Icons.search, color: muted, size: 23),
          ),
          IconButton(
            tooltip: 'Sort',
            onPressed: onSort,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 38, minHeight: 40),
            icon: Icon(Icons.tune, color: muted, size: 23),
          ),
          IconButton(
            tooltip: 'More',
            onPressed: onMore,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
            icon: Icon(Icons.more_vert, color: muted, size: 22),
          ),
        ],
      ),
    );
  }
}

/// Vote pill + comment pill + refresh / share circles, like the post view.
class _VoteBar extends StatelessWidget {
  const _VoteBar({
    required this.post,
    required this.onLike,
    required this.onDislike,
    required this.onComments,
    required this.onRefresh,
    required this.onShare,
  });

  final Confession post;
  final VoidCallback onLike;
  final VoidCallback onDislike;
  final VoidCallback onComments;
  final VoidCallback onRefresh;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurface.withValues(alpha: 0.6);
    const up = AppTheme.accent;
    const down = Color(0xFF7193FF);
    final likeColor = post.liked ? up : muted;
    final dislikeColor = post.disliked ? down : muted;
    final countColor = post.liked
        ? up
        : post.disliked
        ? down
        : scheme.onSurface;
    final pillBorder = post.liked
        ? up
        : post.disliked
        ? down
        : scheme.outline;

    Widget circular(IconData icon, String tooltip, VoidCallback onTap) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: scheme.outline, width: 1.5),
            ),
            child: Icon(icon, color: scheme.onSurface, size: 18),
          ),
        ),
      );
    }

    return Row(
      children: [
        // Up / count / down in one pill.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: pillBorder, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onLike,
                child: Tooltip(
                  message: 'Upvote',
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: ArrowUpIcon(size: 16, color: likeColor),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${post.likes}',
                style: TextStyle(
                  color: countColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              Container(width: 1, height: 14, color: scheme.outline),
              const SizedBox(width: 8),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onDislike,
                child: Tooltip(
                  message: 'Downvote',
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: ArrowDownIcon(size: 16, color: dislikeColor),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        // Comment pill — focusing the composer, not opening another page.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onComments,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: scheme.outline, width: 1.5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Tooltip(
                  message: 'Comments',
                  child: MessageCircleIcon(size: 16, color: scheme.onSurface),
                ),
                const SizedBox(width: 7),
                Text(
                  '${post.comments.length}',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        const Spacer(),
        circular(Icons.cached, 'Refresh', onRefresh),
        const SizedBox(width: 8),
        circular(Icons.ios_share, 'Share', onShare),
      ],
    );
  }
}

/// One comment: avatar, name (+ badges), body, like count.
class _CommentTile extends StatelessWidget {
  const _CommentTile({required this.comment, required this.onMore});

  final Comment comment;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurface.withValues(alpha: 0.6);

    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UserAvatar(name: comment.displayName, size: 32),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 3,
                  children: [
                    Text(
                      comment.displayName,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (comment.isAdmin)
                      const _Badge(label: 'ADMIN', color: AppTheme.accent)
                    else if (comment.isAuthor)
                      const _Badge(label: 'OP', color: AppTheme.accent),
                    Text(
                      timeAgo(comment.createdAt),
                      style: TextStyle(color: muted, fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  comment.text,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ArrowUpIcon(
                      size: 14,
                      color: comment.liked ? AppTheme.accent : muted,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${comment.likes}',
                      style: TextStyle(
                        color: muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onMore,
            child: Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.surfaceContainerHighest,
              ),
              child: Icon(
                Icons.keyboard_arrow_down,
                color: scheme.onSurface,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tiny ADMIN / OP chip next to a commenter's name.
class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Comment composer pinned to the bottom, with an emoji panel toggle.
class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focusNode,
    required this.sending,
    required this.showEmoji,
    required this.onToggleEmoji,
    required this.onFieldTap,
    required this.onFullScreen,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool sending;
  final bool showEmoji;
  final VoidCallback onToggleEmoji;
  final VoidCallback onFieldTap;
  final VoidCallback onFullScreen;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant, width: 1)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Emoji / keyboard toggle.
          SizedBox(
            width: 40,
            height: 44,
            child: IconButton(
              tooltip: showEmoji ? 'Keyboard' : 'Emoji',
              onPressed: onToggleEmoji,
              padding: EdgeInsets.zero,
              icon: Icon(
                showEmoji
                    ? Icons.keyboard_outlined
                    : Icons.emoji_emotions_outlined,
                color: showEmoji
                    ? AppTheme.accent
                    : AppTheme.gray,
                size: 24,
              ),
            ),
          ),
          // Expands the composer into a proper full-screen editor.
          SizedBox(
            width: 40,
            height: 44,
            child: IconButton(
              tooltip: 'Full screen',
              onPressed: onFullScreen,
              padding: EdgeInsets.zero,
              icon: const Icon(
                Icons.open_in_full,
                color: AppTheme.gray,
                size: 21,
              ),
            ),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              minLines: 1,
              maxLines: 4,
              onTap: onFieldTap,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 14),
              cursorColor: AppTheme.accent,
              decoration: InputDecoration(
                prefixIcon: const Icon(
                  Icons.add,
                  color: AppTheme.gray,
                  size: 20,
                ),
                hintText: 'Join the conversation',
                hintStyle: const TextStyle(
                  color: Color(0xFF6E6E6E),
                  fontSize: 14,
                ),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                    width: 1.5,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: const BorderSide(
                    color: AppTheme.accent,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 9),
          SizedBox(
            width: 42,
            height: 42,
            child: sending
                ? const Padding(
                    padding: EdgeInsets.all(11),
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: AppTheme.accent,
                    ),
                  )
                : IconButton(
                    tooltip: 'Send',
                    onPressed: onSend,
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      Icons.send_rounded,
                      color: AppTheme.accent,
                      size: 24,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Emoji panel shown above the composer — taps insert at the caret.
class _EmojiPicker extends StatelessWidget {
  const _EmojiPicker({required this.onPick});

  final ValueChanged<String> onPick;

  static const List<String> _emojis = [
    '😀',
    '😂',
    '🤣',
    '😊',
    '😍',
    '😘',
    '😜',
    '🤔',
    '😴',
    '😭',
    '😤',
    '😎',
    '🥳',
    '😢',
    '🙄',
    '😡',
    '👍',
    '👎',
    '🙏',
    '👏',
    '💪',
    '🤝',
    '💯',
    '🔥',
    '❤️',
    '💔',
    '✨',
    '🎉',
    '☕',
    '🌙',
    '⭐',
    '🌸',
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant, width: 1)),
      ),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final emoji in _emojis)
            InkWell(
              onTap: () => onPick(emoji),
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 40,
                height: 40,
                child: Center(
                  child: Text(
                    emoji,
                    style: const TextStyle(fontSize: 22, height: 1),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// What the full-screen editor hands back: the draft and whether it was sent.
class _FullCommentResult {
  const _FullCommentResult(this.text, this.sent);

  final String text;
  final bool sent;
}

/// A proper full-screen comment editor: the post context stays visible, the
/// text field grows with the keyboard, and the draft survives backing out.
class _FullCommentPage extends StatefulWidget {
  const _FullCommentPage({
    required this.post,
    required this.initial,
    required this.onSend,
  });

  final Confession post;
  final String initial;
  final Future<void> Function(String text) onSend;

  @override
  State<_FullCommentPage> createState() => _FullCommentPageState();
}

class _FullCommentPageState extends State<_FullCommentPage> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();
  bool _emoji = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _controller.text = widget.initial;
    _controller.selection = TextSelection.collapsed(
      offset: _controller.text.length,
    );
    // Ask after the route's focus scope exists, so the keyboard opens even
    // when this page is pushed as a fullscreenDialog.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) FocusScope.of(context).requestFocus(_focus);
    });
  }

  @override
  void dispose() {
    _focus.unfocus();
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _close() =>
      Navigator.of(context).pop(_FullCommentResult(_controller.text, false));

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    await widget.onSend(text);
    if (mounted) {
      Navigator.of(context).pop(_FullCommentResult(text, true));
    }
  }

  void _insertEmoji(String emoji) {
    final value = _controller.text;
    final selection = _controller.selection;
    final start = selection.isValid ? selection.start : value.length;
    final end = selection.isValid && selection.end > start
        ? selection.end
        : start;
    _controller.value = TextEditingValue(
      text: value.replaceRange(start, end, emoji),
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final community = widget.post.communityName.trim().isEmpty
        ? 'guffsansar'
        : widget.post.communityName.trim();
    final preview = (widget.post.title?.trim().isNotEmpty ?? false)
        ? widget.post.title!.trim()
        : widget.post.text.trim();

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        leading: IconButton(
          tooltip: 'Close',
          onPressed: _close,
          icon: Icon(Icons.close, color: Theme.of(context).colorScheme.onSurface, size: 22),
        ),
        title: Text(
          'Write a comment',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _sending ? null : _send,
            child: _sending
                ? const Padding(
                    padding: EdgeInsets.all(6),
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: AppTheme.accent,
                    ),
                  )
                : const Text(
                    'Post',
                    style: TextStyle(
                      color: AppTheme.accent,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // What the comment belongs to.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: scheme.surfaceContainerHighest,
              child: Row(
                children: [
                  UserAvatar(name: widget.post.anonymousName, size: 30),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'r/$community',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppTheme.gray,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                autofocus: true,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 15,
                  height: 1.5,
                ),
                cursorColor: AppTheme.accent,
                decoration: const InputDecoration(
                  hintText: 'Join the conversation',
                  hintStyle: TextStyle(color: Color(0xFF6E6E6E), fontSize: 15),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.fromLTRB(16, 14, 16, 14),
                ),
              ),
            ),
            if (_emoji) _EmojiPicker(onPick: _insertEmoji),
            Container(
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                border: Border(
                  top: BorderSide(color: scheme.outlineVariant, width: 1),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: _emoji ? 'Keyboard' : 'Emoji',
                    onPressed: () => setState(() => _emoji = !_emoji),
                    icon: Icon(
                      _emoji
                          ? Icons.keyboard_outlined
                          : Icons.emoji_emotions_outlined,
                      color: _emoji
                          ? AppTheme.accent
                          : AppTheme.gray,
                      size: 22,
                    ),
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.only(right: 14),
                    child: Text(
                      '${_controller.text.length} characters',
                      style: const TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
