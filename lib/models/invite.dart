/// Private-community invite models (Android guide §4).
///
/// Only a *hash* of the invite token is stored server-side; the raw token
/// is returned exactly once when the owner creates the invite. The link
/// must be shown/copied immediately and can never be re-displayed.
library;

/// `mode` = one use (`single`) or unlimited-until-expiry (`reusable`).
enum InviteMode {
  single('single'),
  reusable('reusable');

  const InviteMode(this.wire);

  final String wire;

  static InviteMode parse(String? raw) =>
      raw == 'reusable' ? InviteMode.reusable : InviteMode.single;
}

/// `expiresInHours` ∈ {1, 24, 168, 720}.
class InviteExpiry {
  const InviteExpiry._();

  static const List<int> allowedHours = [1, 24, 168, 720];
  static const int defaultHours = 168;
}

/// Community summary shown on the invite preview screen.
class PreviewCommunity {
  const PreviewCommunity({
    required this.name,
    this.description = '',
    this.avatar = '',
    this.memberCount = 0,
    this.isPrivate = true,
    this.ownerId = '',
    this.communityId = '',
  });

  factory PreviewCommunity.fromJson(Map<String, dynamic> json) =>
      PreviewCommunity(
        name: json['name']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        avatar: (json['avatar'] ?? json['icon'] ?? '').toString(),
        memberCount: _asInt(json['memberCount'] ?? json['members']),
        isPrivate: json['isPrivate'] == true || json['privacy'] == 'private',
        ownerId: (json['ownerId'] ?? json['owner'] ?? '').toString(),
        communityId: (json['_id'] ?? json['id'] ?? '').toString(),
      );

  final String name;
  final String description;
  final String avatar;
  final int memberCount;
  final bool isPrivate;
  final String ownerId;
  final String communityId;
}

int _asInt(Object? value) {
  if (value is num) return value.toInt();
  // `members` may be a list rather than a count.
  if (value is List) return value.length;
  return 0;
}

/// Invite metadata returned by preview (never includes the raw token).
class InviteInfo {
  const InviteInfo({
    this.id = '',
    this.mode = InviteMode.single,
    this.expiry = '',
    this.label = '',
  });

  factory InviteInfo.fromJson(Map<String, dynamic> json) => InviteInfo(
    id: (json['_id'] ?? json['id'] ?? json['inviteId'] ?? '').toString(),
    mode: InviteMode.parse(json['mode']?.toString()),
    expiry:
        (json['expiresAt'] ??
                json['expiry'] ??
                json['expiresInHours'] ??
                '')
            .toString(),
    label: json['label']?.toString() ?? '',
  );

  final String id;
  final InviteMode mode;
  final String expiry;
  final String label;
}

/// `GET /api/communities/invites/{token}` response.
class InvitePreview {
  const InvitePreview({required this.community, required this.invite});

  factory InvitePreview.fromJson(Map<String, dynamic> json) {
    final communityRaw = json['community'];
    final inviteRaw = json['invite'];
    return InvitePreview(
      community: PreviewCommunity.fromJson(
        communityRaw is Map
            ? Map<String, dynamic>.from(communityRaw)
            : const <String, dynamic>{},
      ),
      invite: InviteInfo.fromJson(
        inviteRaw is Map
            ? Map<String, dynamic>.from(inviteRaw)
            : const <String, dynamic>{},
      ),
    );
  }

  final PreviewCommunity community;
  final InviteInfo invite;
}

/// `GET /api/communities/check-alias` response.
class AliasAvailability {
  const AliasAvailability({required this.available, required this.valid});

  factory AliasAvailability.fromJson(Map<String, dynamic> json) =>
      AliasAvailability(
        available: json['available'] == true,
        valid: json['valid'] == true,
      );

  final bool available;
  final bool valid;
}

/// `POST /api/communities/{id}/invites` result. [token] is returned once.
class CreatedInvite {
  const CreatedInvite({required this.invite, required this.token});

  factory CreatedInvite.fromJson(Map<String, dynamic> json) {
    final inviteRaw = json['invite'];
    return CreatedInvite(
      invite: InviteInfo.fromJson(
        inviteRaw is Map
            ? Map<String, dynamic>.from(inviteRaw)
            : const <String, dynamic>{},
      ),
      token: (json['token'] ?? '').toString(),
    );
  }

  final InviteInfo invite;
  final String token;

  /// `https://<app-host>/invite/<token>` — the deep-link form.
  String linkFor(String appHost) => 'https://$appHost/invite/$token';
}

/// `POST /api/communities/invites/{token}/redeem` result.
class RedeemResult {
  const RedeemResult({
    required this.communityName,
    required this.alias,
    required this.joined,
    this.community = const {},
  });

  factory RedeemResult.fromJson(Map<String, dynamic> json) {
    final communityRaw = json['community'];
    final community = communityRaw is Map
        ? Map<String, dynamic>.from(communityRaw)
        : const <String, dynamic>{};
    return RedeemResult(
      communityName:
          (community['name'] ?? json['communityName'] ?? '').toString(),
      alias: (community['alias'] ?? json['alias'] ?? '').toString(),
      joined: json['joined'] == true || community['joined'] == true,
      community: community,
    );
  }

  final String communityName;
  final String alias;
  final bool joined;
  final Map<String, dynamic> community;
}

/// Community member (alias only — never account name / userId display).
class CommunityMember {
  const CommunityMember({required this.userId, required this.alias});

  factory CommunityMember.fromJson(Map<String, dynamic> json) =>
      CommunityMember(
        userId: (json['userId'] ?? json['_id'] ?? json['id'] ?? '').toString(),
        alias: (json['alias'] ?? json['anonymousName'] ?? '').toString(),
      );

  /// Used only to address owner endpoints (`PATCH .../members/{userId}`),
  /// never rendered as an account name.
  final String userId;
  final String alias;
}

/// Alias rules (§4): 3–20 chars `[a-z0-9_-]`, reserved names blocked.
class AliasRules {
  const AliasRules._();

  static const int minLength = 3;
  static const int maxLength = 20;

  static final RegExp _pattern = RegExp(r'^[a-z0-9_-]+$');

  static final Set<String> reserved = {
    'admin',
    'administrator',
    'anonymous',
    'mod',
    'moderator',
    'owner',
    'official',
    'system',
    'guff',
    'guffsansar',
    'support',
    'staff',
    'help',
    'root',
    'null',
    'undefined',
    'me',
    'you',
  };

  /// Client-side pre-check; the server re-validates.
  static bool isValidFormat(String alias) {
    final a = alias.trim().toLowerCase();
    if (a.length < minLength || a.length > maxLength) return false;
    return _pattern.hasMatch(a);
  }

  static bool isReserved(String alias) => reserved.contains(alias.trim().toLowerCase());

  static String normalize(String alias) => alias.trim().toLowerCase();
}
