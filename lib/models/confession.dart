/// Confession (post) + comment shapes as the backend serialises them.
/// `userId`/`likedBy` are stripped server-side, so the model only carries
/// public fields plus the viewer flags (`liked`, `disliked`, `mine`).
class Confession {
  Confession({
    required this.id,
    required this.shortId,
    this.title,
    required this.text,
    required this.category,
    required this.tags,
    required this.communityName,
    required this.anonymousName,
    required this.likes,
    required this.views,
    required this.isPremium,
    required this.isAd,
    this.createdAt,
    required this.comments,
    required this.liked,
    required this.disliked,
    required this.mine,
    this.feedReason,
    this.communityId = '',
    this.privateCommunity = false,
  });

  factory Confession.fromJson(Map<String, dynamic> json) {
    final rawComments = json['comments'];
    return Confession(
      id: json['_id']?.toString() ?? '',
      shortId: json['shortId']?.toString() ?? '',
      title: json['title'] as String?,
      text: json['text']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      tags: json['tags'] is List
          ? (json['tags'] as List).map((t) => t.toString()).toList()
          : const <String>[],
      communityName: json['communityName']?.toString() ?? '',
      anonymousName: json['anonymousName']?.toString() ?? 'Anonymous',
      likes: (json['likes'] as num?)?.toInt() ?? 0,
      views: (json['views'] as num?)?.toInt() ?? 0,
      isPremium: json['isPremium'] == true,
      isAd: json['isAd'] == true,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
      comments: rawComments is List
          ? [
              for (final c in rawComments)
                Comment.fromJson(Map<String, dynamic>.from(c as Map)),
            ]
          : const <Comment>[],
      liked: json['liked'] == true,
      disliked: json['disliked'] == true,
      mine: json['mine'] == true,
      feedReason: FeedReason.parse(json['feedReason']?.toString()),
      communityId: (json['communityId'] ?? json['community'] ?? '').toString(),
      privateCommunity:
          json['private'] == true ||
          json['isPrivate'] == true ||
          json['communityPrivate'] == true,
    );
  }

  // Mutable so like/comment responses can update counts in place without
  // rebuilding whole feed lists.
  String id;
  String shortId;
  String? title;
  String text;
  String category;
  List<String> tags;
  String communityName;
  String anonymousName;
  int likes;
  int views;
  bool isPremium;
  bool isAd;
  DateTime? createdAt;
  List<Comment> comments;
  bool liked;
  bool disliked;
  bool mine;

  /// Why the post is in the mix — `"popular" | "rising" | "discovery"`.
  /// Present on ranked (`best`) feeds when the backend reports it.
  FeedReason? feedReason;

  /// Owning community id when the backend sends it (for `c:<id>` realtime).
  String communityId;

  /// Whether the post lives in a private community. Private-community
  /// content is never cached on disk (Android guide §5).
  bool privateCommunity;

  /// Id accepted by `/confession/:id` (short id preferred — it's also the
  /// shareable link form the web app uses).
  String get linkId => shortId.isNotEmpty ? shortId : id;
}

/// `feedReason` from the ranked feed. Unknown values parse to null.
enum FeedReason {
  popular('popular'),
  rising('rising'),
  discovery('discovery');

  const FeedReason(this.wire);

  final String wire;

  static FeedReason? parse(String? raw) {
    switch (raw) {
      case 'popular':
        return FeedReason.popular;
      case 'rising':
        return FeedReason.rising;
      case 'discovery':
        return FeedReason.discovery;
      default:
        return null;
    }
  }

  /// Small human label for the badge.
  String get label => switch (this) {
    FeedReason.popular => 'Popular',
    FeedReason.rising => 'Rising',
    FeedReason.discovery => 'Discovery',
  };
}

/// Feed sort modes (Android guide §2).
enum FeedSort {
  /// Omitted `sort` — Best: 60% popular / 25% rising / 15% discovery.
  best(null, 'Best'),

  /// `sort=trending` — last-30-minute engagement velocity.
  trending('trending', 'Trending'),

  /// `sort=top` — lifetime net votes.
  top('top', 'Top'),

  /// `sort=new` — chronological.
  newest('new', 'New');

  const FeedSort(this.wire, this.label);

  /// Query value; `null` for [best] (parameter omitted).
  final String? wire;

  /// Chip label.
  final String label;
}

class Comment {
  Comment({
    required this.id,
    required this.text,
    this.createdAt,
    this.isAuthor = false,
    this.authorName,
    this.isAdmin = false,
    this.likes = 0,
    this.liked = false,
    this.disliked = false,
    this.parentId,
  });

  factory Comment.fromJson(Map<String, dynamic> json) => Comment(
    id: json['_id']?.toString() ?? '',
    text: json['text']?.toString() ?? '',
    createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
    isAuthor: json['isAuthor'] == true,
    authorName: json['authorName'] as String?,
    isAdmin: json['isAdmin'] == true,
    likes: (json['likes'] as num?)?.toInt() ?? 0,
    liked: json['liked'] == true,
    disliked: json['disliked'] == true,
    parentId: json['parentId']?.toString(),
  );

  final String id;
  final String text;
  final DateTime? createdAt;
  final bool isAuthor;
  final String? authorName;
  final bool isAdmin;
  final int likes;
  final bool liked;
  final bool disliked;

  /// Parent comment id for threaded replies; `null` = top-level.
  final String? parentId;

  String get displayName => (authorName?.trim().isNotEmpty ?? false)
      ? authorName!.trim()
      : 'Anonymous';
}

/// One page of `GET /feed`.
class FeedPage {
  const FeedPage({
    required this.posts,
    required this.total,
    required this.page,
    required this.totalPages,
    this.sort,
    this.ads = const <dynamic>[],
  });

  factory FeedPage.fromJson(Map<String, dynamic> json) {
    final raw = json['confessions'];
    return FeedPage(
      posts: raw is List
          ? [
              for (final p in raw)
                Confession.fromJson(Map<String, dynamic>.from(p as Map)),
            ]
          : const <Confession>[],
      total: (json['total'] as num?)?.toInt() ?? 0,
      page: (json['page'] as num?)?.toInt() ?? 1,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
      sort: json['sort']?.toString(),
      ads: json['ads'] is List ? List<dynamic>.from(json['ads'] as List) : const <dynamic>[],
    );
  }

  final List<Confession> posts;
  final int total;
  final int page;
  final int totalPages;

  /// Echoed sort mode (e.g. `"hot"`, `"new"`, `"top"`).
  final String? sort;

  /// Inline ads payload passed through untouched (`ads` in the response).
  final List<dynamic> ads;
}
