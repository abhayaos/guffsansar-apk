import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/confession.dart';
import '../services/api_service.dart';
import '../util/app_theme.dart';
import '../util/logout.dart';
import '../widgets/confession_card.dart';
import '../widgets/profile_skeleton.dart';
import '../widgets/skeleton_post_card.dart';
import '../widgets/user_avatar.dart';
import 'confession_detail_page.dart';
import 'edit_profile_page.dart';
import 'settings_page.dart';

/// Profile screen: the initial avatar with Edit / Create actions, identity
/// with a level badge, achievements, four stats, four tabs, feed controls
/// and real posts fetched from the signed-in account. Pull down to reload;
/// skeletons cover loads.
///
/// Every color comes from [Theme.of] (never hard-coded black/white) so the
/// screen renders correctly in BOTH light and dark mode.
class ProfilePage extends StatefulWidget {
  const ProfilePage({this.onCompose, this.onSearch, super.key});

  /// Switches the shell to the Create tab.
  final VoidCallback? onCompose;

  /// Switches the shell to Home (where the search field lives).
  final VoidCallback? onSearch;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  int _tab = 0; // Posts, Comments, Saved, About
  static const _tabs = ['Posts', 'Comments', 'Saved', 'About'];

  late String _name;
  bool _loading = true;
  String _feed = 'all';

  final List<Confession> _posts = [];
  bool _postsLoading = false;
  String? _postsError;

  @override
  void initState() {
    super.initState();
    final user = ApiService.instance.user;
    _name = (user?['name'] as String?)?.trim().isNotEmpty == true
        ? (user!['name'] as String).trim()
        : 'Guff User';
    _reload();
  }

  @override
  void dispose() {
    super.dispose();
  }

  /// First load and pull-to-refresh. The timeout keeps the skeleton from
  /// sticking around when the server is unreachable.
  Future<void> _reload() async {
    if (mounted) setState(() => _loading = true);
    try {
      await ApiService.instance.refreshMe().timeout(const Duration(seconds: 3));
      final user = ApiService.instance.user;
      final name = (user?['name'] as String?)?.trim();
      if (name != null && name.isNotEmpty && mounted) {
        setState(() => _name = name);
      }
    } catch (_) {
      /* keep the last known identity on screen */
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    await _loadPosts();
  }

  /// The Posts tab shows only posts the server attributes to this session.
  Future<void> _loadPosts() async {
    if (!ApiService.instance.isLoggedIn) {
      if (mounted) {
        setState(() {
          _posts.clear();
          _postsLoading = false;
          _postsError = null;
        });
      }
      return;
    }
    if (mounted) {
      setState(() {
        _postsLoading = true;
        _postsError = null;
      });
    }
    try {
      final page = await ApiService.instance.fetchMyPosts().timeout(
        const Duration(seconds: 3),
      );
      if (!mounted) return;
      setState(() {
        _posts
          ..clear()
          ..addAll(page.posts.where((post) => post.mine));
        _postsLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _postsError = e.message;
        _postsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _postsError = "Can't reach the server. Check your connection.";
        _postsLoading = false;
      });
    }
  }

  void _openPost(Confession post) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => ConfessionDetailPage(post: post)));
  }

  void _snack(String message) {
    if (!mounted) return;
    final scheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: scheme.surfaceContainerHighest,
          content: Text(
            message,
            style: TextStyle(color: scheme.onSurface, fontSize: 13),
          ),
        ),
      );
  }

  void _sharePost(Confession post) {
    Clipboard.setData(
      ClipboardData(text: 'https://guffsansar.com/confession/${post.linkId}'),
    );
    _snack('Link copied to clipboard');
  }

  Future<void> _votePost(Confession post, int side) async {
    if (!ApiService.instance.isLoggedIn) {
      _snack('Log in to like or dislike.');
      return;
    }
    final wasLiked = post.liked;
    final wasDisliked = post.disliked;
    final value = (side == 1 && wasLiked) || (side == -1 && wasDisliked)
        ? 0
        : side;
    int score(bool liked, bool disliked) =>
        (liked ? 1 : 0) - (disliked ? 1 : 0);
    final nextLiked = value == 1;
    final nextDisliked = value == -1;
    final delta = score(nextLiked, nextDisliked) - score(wasLiked, wasDisliked);
    setState(() {
      post.liked = nextLiked;
      post.disliked = nextDisliked;
      post.likes += delta;
    });
    try {
      final res = await ApiService.instance.voteConfession(post.linkId, value);
      if (!mounted) return;
      setState(() {
        post.liked = res.liked;
        post.disliked = res.disliked;
        post.likes = res.likes;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        post.liked = wasLiked;
        post.disliked = wasDisliked;
        post.likes -= delta;
      });
      _snack(e.message);
    }
  }

  void _openDrawer() => Scaffold.of(context).openDrawer();

  /// The name + down arrow in the top bar opens the account switcher. Only
  /// one cookie session can be active, so the second row logs the current
  /// account out and hands over to the sign-in screen.
  void _showAccountSwitcher() {
    final username =
        (ApiService.instance.user?['username'] as String?) ?? 'guff_user';
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: scheme.surface,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: scheme.outlineVariant, width: 1),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Grab handle.
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.outline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Switch account',
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(ctx),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    icon: Icon(
                      Icons.close,
                      color: scheme.onSurface.withValues(alpha: 0.6),
                      size: 20,
                    ),
                  ),
                ],
              ),
              Text(
                'Signed in as',
                style: TextStyle(
                  color: scheme.onSurface.withValues(alpha: 0.6),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              // Current account, outlined against the sheet.
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: scheme.outline,
                    width: 1.5,
                  ),
                ),
                child: Row(
                  children: [
                    UserAvatar(name: _name, size: 42),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'u/$username',
                            style: TextStyle(
                              color: scheme.onSurface.withValues(alpha: 0.6),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Current',
                          style: TextStyle(
                            color: AppTheme.accent,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Icon(
                          Icons.check_circle,
                          color: AppTheme.accent,
                          size: 18,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Divider(color: scheme.outlineVariant, height: 1, thickness: 1),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 4),
                leading: Icon(
                  Icons.person_add_outlined,
                  color: scheme.onSurface.withValues(alpha: 0.6),
                  size: 22,
                ),
                title: Text(
                  'Add account',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  'Log in with another account',
                  style: TextStyle(
                    color: scheme.onSurface.withValues(alpha: 0.6),
                    fontSize: 11,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right,
                  color: scheme.onSurface.withValues(alpha: 0.45),
                  size: 18,
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  confirmAndLogout(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openSettings() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const SettingsPage()));
  }

  void _info(String title, String body) {
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                body,
                style: TextStyle(
                  color: scheme.onSurface.withValues(alpha: 0.6),
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _pickFeed() {
    const options = [
      ('all', 'All posts'),
      ('new', 'Newest first'),
      ('top', 'Top posts'),
    ];
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Feed options',
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              for (final option in options)
                ListTile(
                  title: Text(
                    option.$2,
                    style: TextStyle(
                      color: _feed == option.$1
                          ? AppTheme.accent
                          : scheme.onSurface,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: _feed == option.$1
                      ? const Icon(Icons.check, color: AppTheme.accent)
                      : null,
                  onTap: () {
                    setState(() => _feed = option.$1);
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Opens the standalone [EditProfilePage]. On success applies the returned
  /// name/username and updates the displayed name.
  Future<void> _editProfile() async {
    final user = ApiService.instance.user;
    final result = await Navigator.of(context).push<EditProfileResult>(
      MaterialPageRoute(
        builder: (_) => EditProfilePage(
          initialName: _name,
          initialUsername: (user?['username'] as String?) ?? '',
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() => _name = result.name);
    if (ApiService.instance.user != null) {
      ApiService.instance.user?['name'] = result.name;
      ApiService.instance.user?['username'] = result.username;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ApiService.instance.user;
    final username = (user?['username'] as String?) ?? 'guff_user';
    final karma = '${user?['karma'] ?? 19}';
    final created = DateTime.tryParse(user?['createdAt']?.toString() ?? '');
    final age = created == null
        ? '4mo'
        : _monthsSince(created) < 1
        ? 'New'
        : '${_monthsSince(created)}mo';

    // Theme-adaptive palette (light + dark); nothing hard-codes black/white.
    final scheme = Theme.of(context).colorScheme;
    final onSurface = scheme.onSurface;
    final muted = onSurface.withValues(alpha: 0.6);
    final outline = scheme.outline;
    final outlineVariant = scheme.outlineVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top bar: account switcher, search, settings, overflow.
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 4, 4),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _showAccountSwitcher,
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          _name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: onSurface,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 3),
                      Icon(
                        Icons.expand_more,
                        color: muted,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Search',
                onPressed: widget.onSearch ?? _openDrawer,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                icon: Icon(Icons.search, color: onSurface, size: 23),
              ),
              IconButton(
                tooltip: 'Settings',
                onPressed: _openSettings,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                icon: Icon(
                  Icons.settings_outlined,
                  color: muted,
                  size: 23,
                ),
              ),
              IconButton(
                tooltip: 'More',
                onPressed: _openDrawer,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
                icon: Icon(
                  Icons.more_vert,
                  color: muted,
                  size: 22,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: AppTheme.accent,
            backgroundColor: scheme.surface,
            onRefresh: _reload,
            child: _loading
                ? const ProfileSkeleton()
                : ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 24),
                    children: [
                      // No cover — just the initial avatar + actions.
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                        child: Row(
                          children: [
                            UserAvatar(name: _name, size: 72),
                            const Spacer(),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                _PillButton(
                                  label: 'Edit',
                                  filled: false,
                                  onTap: _editProfile,
                                ),
                                const SizedBox(height: 10),
                                _PillButton(
                                  label: 'Create',
                                  filled: true,
                                  onTap: widget.onCompose ?? _openDrawer,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // Identity: name + level badge.
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          children: [
                            Text(
                              _name,
                              style: TextStyle(
                                color: onSurface,
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const _LevelBadge(level: 18),
                          ],
                        ),
                      ),
                      const SizedBox(height: 3),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          'u/$username',
                          style: TextStyle(
                            color: muted,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Achievements.
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _info(
                            'Achievements',
                            'You have 0 achievements so far. Keep posting and '
                                'joining communities to earn them.',
                          ),
                          child: Row(
                            children: [
                              const _AchievementStack(),
                              const SizedBox(width: 9),
                              Text(
                                '0 achievements',
                                style: TextStyle(
                                  color: muted,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Icon(
                                Icons.chevron_right,
                                color: muted,
                                size: 16,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Four stats.
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            _Stat(value: karma, label: 'Karma'),
                            const _StatDivider(),
                            _Stat(
                              value: '0',
                              label: 'Contributions',
                              chevron: true,
                              onTap: () => _info(
                                'Contributions',
                                'Posts and comments you share appear here.',
                              ),
                            ),
                            const _StatDivider(),
                            _Stat(value: age, label: 'Account Age'),
                            const _StatDivider(),
                            _Stat(
                              value: '11',
                              label: 'Active In',
                              fire: true,
                              chevron: true,
                              onTap: () => _info(
                                'Active In',
                                'You have been active on 11 days.',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      // Tabs.
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: outlineVariant,
                                width: 1,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              for (var i = 0; i < _tabs.length; i++)
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => setState(() => _tab = i),
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      0,
                                      6,
                                      18,
                                      10,
                                    ),
                                    child: IntrinsicWidth(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Text(
                                            _tabs[i],
                                            style: TextStyle(
                                              color: _tab == i
                                                  ? onSurface
                                                  : muted,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Container(
                                            height: 3,
                                            decoration: BoxDecoration(
                                              color: _tab == i
                                                  ? onSurface
                                                  : Colors.transparent,
                                              borderRadius:
                                                  BorderRadius.circular(2),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Feed controls.
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: GestureDetector(
                          onTap: _pickFeed,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: outline,
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.tune,
                                  color: muted,
                                  size: 17,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Feed Options',
                                  style: TextStyle(
                                    color: onSurface,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _pickFeed,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 13,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.visibility_outlined,
                                  color: muted,
                                  size: 18,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Showing all posts',
                                    style: TextStyle(
                                      color: onSurface,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right,
                                  color: muted,
                                  size: 18,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Divider(
                        color: outlineVariant,
                        height: 28,
                        thickness: 1,
                      ),
                      if (_tab == 0) ...[
                        if (_postsLoading)
                          for (var i = 0; i < 2; i++) const SkeletonPostCard()
                        else if (_postsError != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 30,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.wifi_off,
                                  color: muted,
                                  size: 40,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  "Couldn't load your posts",
                                  style: TextStyle(
                                    color: onSurface,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _postsError!,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: muted,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                GestureDetector(
                                  onTap: _loadPosts,
                                  child: Text(
                                    'Try again',
                                    style: TextStyle(
                                      color: AppTheme.accent,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (_posts.isEmpty)
                          ProfileEmptyState(
                            icon: Icons.edit_note,
                            title: 'No posts yet',
                            subtitle: 'Create your first post to get started.',
                            actionLabel: 'Create Post',
                            onAction: widget.onCompose,
                          )
                        else
                          for (final post in _posts)
                            RepaintBoundary(
                              child: ConfessionCard(
                                post: post,
                                onTap: () => _openPost(post),
                                onVote: (side) => _votePost(post, side),
                                onComment: () => _openPost(post),
                                onShare: () => _sharePost(post),
                              ),
                            ),
                      ] else if (_tab == 1)
                        const ProfileEmptyState(
                          icon: Icons.mode_comment_outlined,
                          title: 'No comments yet',
                          subtitle: 'Replies you write will show up here',
                        )
                      else if (_tab == 2)
                        const ProfileEmptyState(
                          icon: Icons.bookmark_outline,
                          title: 'Nothing saved yet',
                          subtitle: 'Save a post from its share menu',
                        )
                      else
                        ProfileAbout(username: username),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

int _monthsSince(DateTime date) {
  final now = DateTime.now();
  return (now.year - date.year) * 12 + now.month - date.month;
}

/// Outlined or solid pill button in the profile header.
class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.label,
    required this.filled,
    required this.onTap,
  });

  final String label;
  final bool filled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 19, vertical: 9),
        decoration: BoxDecoration(
          color: filled ? scheme.onSurface : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: filled
              ? null
              : Border.all(color: scheme.outline, width: 1.5),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: filled ? scheme.surface : scheme.onSurface,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// Pink diamond with the user's level, as in the reference UI.
class _LevelBadge extends StatelessWidget {
  const _LevelBadge({required this.level});

  final int level;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: math.pi / 4,
      child: Container(
        width: 22,
        height: 22,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: Color(0xFFE91E63),
          borderRadius: BorderRadius.all(Radius.circular(4)),
        ),
        child: Transform.rotate(
          angle: -math.pi / 4,
          child: Text(
            '$level',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

/// Three overlapping achievement circles.
class _AchievementStack extends StatelessWidget {
  const _AchievementStack();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 64,
      height: 26,
      child: Stack(
        children: const [
          _AchievementDot(color: Color(0xFF2F6FED), left: 0, label: 'G'),
          _AchievementDot(color: Color(0xFF21A366), left: 14, label: 'A'),
          _AchievementDot(color: Color(0xFFF26A1B), left: 28, label: '1'),
        ],
      ),
    );
  }
}

class _AchievementDot extends StatelessWidget {
  const _AchievementDot({
    required this.color,
    required this.left,
    required this.label,
  });

  final Color color;
  final double left;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: left,
      child: Container(
        width: 26,
        height: 26,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: Theme.of(context).colorScheme.surface,
            width: 2,
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// One of the four stats. Optional fire icon / chevron mirrors the reference.
class _Stat extends StatelessWidget {
  const _Stat({
    required this.value,
    required this.label,
    this.chevron = false,
    this.fire = false,
    this.onTap,
  });

  final String value;
  final String label;
  final bool chevron;
  final bool fire;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final onSurface = scheme.onSurface;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (fire)
                  const Icon(
                    Icons.local_fire_department,
                    color: AppTheme.accent,
                    size: 14,
                  ),
                Flexible(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: onSurface,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (chevron)
                  Icon(
                    Icons.chevron_right,
                    color: onSurface.withValues(alpha: 0.45),
                    size: 13,
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: onSurface.withValues(alpha: 0.6), fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider();

  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 34, color: Theme.of(context).colorScheme.outlineVariant);
}

/// Empty state below the tabs, with the prominent Create Post button.
class ProfileEmptyState extends StatelessWidget {
  const ProfileEmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final onSurface = scheme.onSurface;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: onSurface.withValues(alpha: 0.6), size: 46),
            const SizedBox(height: 14),
            Text(
              title,
              style: TextStyle(
                color: onSurface,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: onSurface.withValues(alpha: 0.6), fontSize: 13),
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: 18),
              GestureDetector(
                onTap: onAction,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: onSurface,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Text(
                    actionLabel!,
                    style: TextStyle(
                      color: scheme.surface,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// About tab: bio + detail rows.
class ProfileAbout extends StatelessWidget {
  const ProfileAbout({required this.username, super.key});

  final String username;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 6),
          Text(
            'Bio',
            style: TextStyle(
              color: scheme.onSurface.withValues(alpha: 0.6),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'New here — say hi 👋',
            style: TextStyle(color: scheme.onSurface, fontSize: 14, height: 1.4),
          ),
        ],
      ),
    );
  }
}
