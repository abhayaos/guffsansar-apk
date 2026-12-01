import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/confession.dart';
import '../services/api_service.dart';
import '../services/realtime_service.dart';
import '../services/seen_post_store.dart';
import '../widgets/app_header.dart';
import '../widgets/confession_card.dart';
import '../widgets/skeleton_post_card.dart';
import 'confession_detail_page.dart';

/// Home tab: search header + live confession feed with pull-to-refresh and
/// endless scrolling.
class HomePage extends StatefulWidget {
  const HomePage({this.refresh, this.communityFilter, super.key});

  /// When this notifier changes (e.g. after a new post), reload page 1.
  final ValueNotifier<int>? refresh;

  /// Set by the drawer to show one community's feed.
  final ValueNotifier<String?>? communityFilter;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _pageSize = 10;

  final List<Confession> _posts = [];
  final ScrollController _scroll = ScrollController();
  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  String _query = '';
  List<Confession> _results = [];
  bool _searching = false;
  String? _searchError;

  int _page = 0;
  int _totalPages = 1;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  // ── Ranked-feed contract (Android guide §2) ────────────────────────────
  final FeedSort _sort = FeedSort.best;

  /// One seed per load cycle; stable across pagination, new on refresh.
  String _seed = newFeedSeed();

  /// `shortId`s currently in the list (de-duplicate appended pages).
  final Set<String> _shownIds = <String>{};

  final SeenPostStore _seen = SeenPostStore.instance;

  // ── Realtime "new posts" pill ──────────────────────────────────────────
  RealtimeService? _realtime;
  StreamSubscription<RealtimeEvent>? _realtimeSub;
  int _newPosts = 0;

  @override
  void initState() {
    super.initState();
    _fetch(reset: true);
    _scroll.addListener(_onScroll);
    widget.refresh?.addListener(_onRefreshSignal);
    widget.communityFilter?.addListener(_onCommunityChanged);
    _initRealtime();
  }

  @override
  void dispose() {
    widget.refresh?.removeListener(_onRefreshSignal);
    widget.communityFilter?.removeListener(_onCommunityChanged);
    _realtimeSub?.cancel();
    _realtime?.dispose();
    _scroll.dispose();
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// Subscribe to `feed` + (when signed in) `u:<userId>`. `u:<id>` is the
  /// only room that receives new private-community posts. Best-effort.
  Future<void> _initRealtime() async {
    if (kIsWeb) return;
    try {
      final api = ApiService.instance;
      await api.init();
      final rooms = <String>['feed'];
      final community = widget.communityFilter?.value?.trim();
      if (community != null && community.isNotEmpty) rooms.add('g:${community.toLowerCase()}');
      final uid = api.userId;
      if (uid != null && uid.isNotEmpty) rooms.add('u:$uid');
      final rt = RealtimeService();
      _realtime = rt;
      _realtimeSub = rt.newPosts.listen((event) {
        // Don't count our own posts; the refresh flow reloads anyway.
        if (!mounted || _loading) return;
        // Private posts arrive only on u:<id>; nothing is cached to disk.
        setState(() => _newPosts += 1);
      });
      await rt.connect(token: api.accessToken, rooms: rooms);
    } catch (_) {
      // Realtime is best-effort; REST polling still works.
    }
  }

  /// A post was published elsewhere in the shell — show it at the top.
  void _onRefreshSignal() {
    if (_query.isNotEmpty) _clearSearch();
    _fetch(reset: true);
  }

  /// The drawer picked a community — reload the feed with that filter.
  void _onCommunityChanged() {
    if (_query.isNotEmpty) _clearSearch();
    _fetch(reset: true);
  }

  void _onScroll() {
    if (_query.isNotEmpty) return;
    if (!_scroll.hasClients || _loading || _loadingMore) return;
    final remaining = _scroll.position.maxScrollExtent - _scroll.offset;
    if (remaining < 400 && _page < _totalPages) _fetch();
  }

  /// Loads a page. `reset` restarts from page 1 (first load / pull-refresh)
  /// with a **new seed**; otherwise the next page is appended with the same
  /// seed. Appended pages are de-duplicated by `shortId`; ids already
  /// painted are sent as `seen` so they sink instead of repeating.
  Future<void> _fetch({bool reset = false}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
        _newPosts = 0;
      });
      // Pull-to-refresh / sort change → fresh shuffle (new seed).
      _seed = newFeedSeed();
    } else {
      setState(() => _loadingMore = true);
    }
    final seenSnapshot = _seen.seenQueryValue();
    try {
      final page = await ApiService.instance.fetchFeed(
        page: reset ? 1 : _page + 1,
        limit: _pageSize,
        sort: _sort,
        seed: _seed,
        seen: seenSnapshot == null ? const [] : seenSnapshot.split(','),
        community: widget.communityFilter?.value,
      );
      if (!mounted) return;
      setState(() {
        if (reset) {
          _posts.clear();
          _shownIds.clear();
        }
        for (final p in page.posts) {
          final key = p.shortId.isNotEmpty ? p.shortId : p.id;
          if (key.isNotEmpty && !_shownIds.add(key)) continue; // de-dup overlap
          _posts.add(p);
          // Track painted ids (24h ring buffer). Private-community ids are
          // memory-only — never written to disk.
          _seen.markSeen(p.shortId.isNotEmpty ? p.shortId : p.id, privateCommunity: p.privateCommunity);
        }
        _page = page.page;
        _totalPages = page.totalPages < 1 ? 1 : page.totalPages;
        _loading = false;
        _loadingMore = false;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _error = "Can't reach the server. Check your connection.";
      });
    }
  }

  /// Opening a post triggers an **in-app reload** of that post, and we
  /// reconcile it again once we return. Tapping always reflects current
  /// server state (fresh likes/comments/views), no app restart needed.
  Future<void> _open(Confession post) async {
    _seen.markSeen(
      post.shortId.isNotEmpty ? post.shortId : post.id,
      privateCommunity: post.privateCommunity,
    );
    // Reload the tapped post in-app (best-effort; cached copy shows first).
    _reloadPost(post); // not awaited — open transition stays smooth
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ConfessionDetailPage(
          post: post,
          // The search icon in the post view jumps back to this field.
          onSearch: () {
            Navigator.of(context).pop();
            _searchFocus.requestFocus();
          },
        ),
      ),
    );
    // On return, re-fetch so votes/comments/views are current in the feed.
    await _reloadPost(post);
  }

  /// `shortId`s currently reloading — those cells show a skeleton.
  final Set<String> _reloadingIds = <String>{};

  /// Re-fetch one post (`GET /confession/:id`) and patch it in place.
  /// While in flight, that post's cell shows a **skeleton reload**.
  Future<void> _reloadPost(Confession post) async {
    final key = post.shortId.isNotEmpty ? post.shortId : post.id;
    // Coalesce duplicate in-flight reloads for the same post — no stampede.
    if (key.isNotEmpty && _reloadingIds.contains(key)) return;
    final showSkeleton = _query.isEmpty; // list is showing the feed
    if (showSkeleton && key.isNotEmpty && mounted) {
      setState(() => _reloadingIds.add(key));
    }
    try {
      final fresh = await ApiService.instance.fetchConfession(post.linkId);
      if (!mounted) return;
      final changed = _applyFresh(post, fresh);
      // One rebuild: drop skeleton + apply patch together.
      if (mounted && (changed || _reloadingIds.remove(key))) {
        _reloadingIds.remove(key);
        setState(() {});
      } else {
        _reloadingIds.remove(key);
      }
    } catch (_) {
      /* keep the cached copy when offline / not visible */
      if (mounted && key.isNotEmpty && _reloadingIds.remove(key)) setState(() {});
    }
  }

  /// Copies mutable public fields from the fresh server copy onto the object
  /// the UI holds (same object ConfessionDetailPage syncs back).
  /// Returns whether anything actually changed (avoid needless rebuilds).
  bool _applyFresh(Confession target, Confession fresh) {
    final changed = target.title != fresh.title ||
        target.text != fresh.text ||
        target.likes != fresh.likes ||
        target.views != fresh.views ||
        target.comments.length != fresh.comments.length ||
        target.liked != fresh.liked ||
        target.disliked != fresh.disliked ||
        target.mine != fresh.mine ||
        target.feedReason != fresh.feedReason;
    target
      ..title = fresh.title
      ..text = fresh.text
      ..likes = fresh.likes
      ..views = fresh.views
      ..comments = fresh.comments
      ..liked = fresh.liked
      ..disliked = fresh.disliked
      ..mine = fresh.mine
      ..feedReason = fresh.feedReason;
    return changed;
  }

  /// Live search. Two characters minimum (the backend's own limit).
  Future<void> _searchFor(String value) async {
    setState(() {
      _query = value;
      _results = const [];
      _searchError = null;
      _searching = value.trim().length >= 2;
    });
    if (!_searching) return;
    try {
      final page = await ApiService.instance.search(value.trim());
      if (!mounted || _query != value) return;
      setState(() {
        _results = page.posts;
        _searching = false;
      });
    } on ApiException catch (e) {
      if (!mounted || _query != value) return;
      setState(() {
        _searchError = e.message;
        _searching = false;
      });
    } catch (_) {
      if (!mounted || _query != value) return;
      setState(() {
        _searchError = "Can't reach the server. Check your connection.";
        _searching = false;
      });
    }
  }

  void _clearSearch() {
    _search.clear();
    setState(() {
      _query = '';
      _results = const [];
      _searchError = null;
      _searching = false;
    });
  }

  /// Reddit-style optimistic vote, shared by every card in the feed.
  Future<void> _vote(Confession post, int side) async {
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

  void _share(Confession post) {
    Clipboard.setData(
      ClipboardData(text: 'https://guffsansar.com/confession/${post.linkId}'),
    );
    _snack('Link copied to clipboard');
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1E2530),
          content: Text(
            message,
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AppHeader(
          controller: _search,
          focusNode: _searchFocus,
          onChanged: _searchFor,
          onClear: _clearSearch,
          onBack: _clearSearch,
        ),
        if (widget.communityFilter != null)
          ValueListenableBuilder<String?>(
            valueListenable: widget.communityFilter!,
            builder: (context, community, _) {
              if (community == null || community.trim().isEmpty) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
                child: GestureDetector(
                  onTap: () => widget.communityFilter!.value = null,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF141C2B),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF3D4654)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.group_outlined,
                          color: Color(0xFFF26A1B),
                          size: 14,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'r/$community',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.close,
                          color: Color(0xFF8E8E93),
                          size: 13,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        Expanded(
          child: Stack(
            children: [
              _buildBody(),
              if (_newPosts > 0 && _query.trim().isEmpty)
                Positioned(
                  top: 8,
                  left: 0,
                  right: 0,
                  child: Center(child: _newPostsPill()),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _newPostsPill() {
    return GestureDetector(
      onTap: () => _fetch(reset: true),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFF26A1B),
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 8, offset: Offset(0, 2))],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.arrow_upward, color: Colors.white, size: 14),
            const SizedBox(width: 6),
            Text(
              _newPosts == 1 ? '1 new post' : '$_newPosts new posts',
              style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_query.trim().isNotEmpty) return _searchView();
    // Error / empty states: still pull-to-refreshable, just centred.
    if (!_loading) {
      if (_posts.isEmpty && _error != null) {
        return _pullable(
          _ErrorState(
            title: "Couldn't load the feed",
            message: _error!,
            onRetry: () => _fetch(reset: true),
          ),
        );
      }
      if (_posts.isEmpty) {
        return _pullable(
          _ErrorState(
            icon: Icons.chat_bubble_outline,
            title: 'No confessions yet',
            message: 'Pull down to refresh — the guff will show up here.',
            onRetry: () => _fetch(reset: true),
          ),
        );
      }
    }

    // Reddit-style: drag down from just under the search bar. While the
    // refresh runs the feed is swapped for skeletons that fill the whole
    // area down to the bottom, so the reload never looks like an empty gap.
    return RefreshIndicator(
      color: const Color(0xFFF26A1B),
      backgroundColor: const Color(0xFF141C2B),
      onRefresh: () => _fetch(reset: true),
      child: _loading ? const SkeletonFeed() : _postList(),
    );
  }

  /// Wraps a centred state so it can still be dragged down to reload.
  Widget _pullable(Widget child) {
    return RefreshIndicator(
      color: const Color(0xFFF26A1B),
      backgroundColor: const Color(0xFF141C2B),
      onRefresh: () => _fetch(reset: true),
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: child,
          ),
        ),
      ),
    );
  }

  /// Search results use the same flat post rows, without pull-to-refresh.
  Widget _searchView() {
    if (_searching) return const SkeletonFeed();
    if (_searchError != null || _results.isEmpty) {
      return Center(
        child: _ErrorState(
          icon: _searchError == null ? Icons.search_off : Icons.wifi_off,
          title: _searchError == null ? 'No matches' : "Couldn't search",
          message: _searchError ?? 'Try a different word or phrase.',
          onRetry: () => _searchFor(_query),
        ),
      );
    }
    return ListView.builder(
      scrollCacheExtent: const ScrollCacheExtent.pixels(600),
      padding: const EdgeInsets.only(top: 6, bottom: 16),
      itemCount: _results.length,
      itemBuilder: (context, index) {
        final post = _results[index];
        return RepaintBoundary(
          child: ConfessionCard(
            post: post,
            onTap: () => _open(post),
            onVote: (side) => _vote(post, side),
            onComment: () => _open(post),
            onShare: () => _share(post),
          ),
        );
      },
    );
  }

  Widget _postList() {
    return ListView.builder(
      scrollCacheExtent: const ScrollCacheExtent.pixels(600),
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 6, bottom: 16),
      itemCount: _posts.length + (_loadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= _posts.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: Color(0xFFF26A1B),
              ),
            ),
          );
        }
        final post = _posts[index];
        final key = post.shortId.isNotEmpty ? post.shortId : post.id;
        // Skeleton reload: cell shimmers while that post re-fetches.
        if (_reloadingIds.contains(key)) {
          return const RepaintBoundary(child: SkeletonPostCard());
        }
        return RepaintBoundary(
          child: ConfessionCard(
            post: post,
            onTap: () => _open(post),
            onVote: (side) => _vote(post, side),
            onComment: () => _open(post),
            onShare: () => _share(post),
          ),
        );
      },
    );
  }
}

/// Shared error / empty state with a retry action.
class _ErrorState extends StatelessWidget {
  const _ErrorState({
    this.icon = Icons.wifi_off,
    required this.title,
    required this.message,
    required this.onRetry,
  });

  final IconData icon;
  final String title;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final onSurface = scheme.onSurface;
    final muted = onSurface.withValues(alpha: 0.6);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: muted, size: 44),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(color: onSurface, fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: muted, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: onRetry,
              style: OutlinedButton.styleFrom(
                foregroundColor: onSurface,
                side: BorderSide(color: scheme.outline, width: 1.5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              ),
              child: const Text('Try again', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}
