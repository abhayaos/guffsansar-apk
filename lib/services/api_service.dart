import 'dart:math';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/app_notification.dart';
import '../models/confession.dart';
import '../models/invite.dart';
import 'token_store.dart';

/// Android package identity sent on every request.
///
/// The backend's CSRF middleware accepts cookie-only (Origin-less) native
/// requests *only* when this header identifies the app — a browser page
/// cannot forge a custom header across origins, so this stands in for the
/// preflight protection the web client gets from CORS.
const String appPackageName = 'np.guffsansar.com';

/// Wrapper for a non-2xx response, carrying the server's own message.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.code, this.retryAfter});

  final String message;
  final int? statusCode;
  final String? code;

  /// Seconds to wait before retrying, from a `429` body's `retryAfter`.
  final int? retryAfter;

  /// `401` token expired → refresh once and retry.
  bool get isUnauthorized => statusCode == 401;

  /// `429` rate limited → honour [retryAfter].
  bool get isRateLimited => statusCode == 429;

  @override
  String toString() => message;
}

/// HTTP layer for the Guff backend: cookie-jar session, `X-App-Package`
/// tagging, and silent access-token refresh on 401.
class ApiService {
  ApiService._();

  static final ApiService instance = ApiService._();

  /// Base URL of the backend. **Defaults to the hosted backend** so a plain
  /// `flutter run` on any device works out of the box; a local `API_BASE`
  /// always wins when provided.
  ///
  ///   production       --dart-define-from-file=env\production.json  (default)
  ///   development      --dart-define-from-file=env\development.json
  ///
  /// or per device with a plain define:
  ///
  ///   emulator (local)  --dart-define=API_BASE=http://10.0.2.2:5000
  ///   phone on your Wi-Fi (local; needs same Wi-Fi + Windows Firewall
  ///   inbound TCP 5000 + current LAN IP) --dart-define=API_BASE=http://192.168.1.80:5000
  ///   NOTE: Android cannot use http://localhost or http://127.0.0.1 to reach
  ///   a backend on your PC, and `API_BASE` is compile-time (`flutter clean`).
  static const String baseUrl = String.fromEnvironment(
    'API_BASE',
    defaultValue: 'https://collegeconfess-backend-1.onrender.com',
  );

  late final Dio _dio;
  late final CookieJar _cookies;

  /// Signed-in user exactly as `/api/auth/me` returns it.
  Map<String, dynamic>? user;

  bool get isLoggedIn => user != null;

  /// Current Bearer access token (also persisted securely). Null when
  /// anonymous; cookie-only sessions rely on the persistent cookie jar.
  String? _accessToken;

  /// Current access token for realtime `{type:'auth', token}`. Never log it.
  String? get accessToken => _accessToken;

  /// Signed-in user id, read-only, for realtime `u:<id>` subscription.
  /// Never rendered as account identity in communities.
  String? get userId {
    final u = user;
    if (u == null) return null;
    return (u['_id'] ?? u['id'] ?? u['userId'] ?? u['sub'])?.toString();
  }

  Future<void>? _initFuture;
  Future<void>? _refreshing;

  Future<void> init() => _initFuture ??= _boot();

  Future<void> _boot() async {
    // Persisted cookies keep a session alive across app restarts. Web has no
    // filesystem for this — the browser's own cookie jar covers it there.
    if (kIsWeb) {
      _cookies = DefaultCookieJar();
    } else {
      try {
        // Time-boxed: the platform channel never answers in widget tests,
        // so waiting forever would wedge startup behind a spinner.
        final dir = await getApplicationDocumentsDirectory().timeout(
          const Duration(seconds: 3),
        );
        _cookies = PersistCookieJar(
          storage: FileStorage('${dir.path}/.cookies'),
        );
      } catch (_) {
        // No platform filesystem (widget tests) — session lives in memory.
        _cookies = DefaultCookieJar();
      }
    }

    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 20),
        headers: const {'Accept': 'application/json'},
      ),
    );
    _dio.interceptors.add(CookieManager(_cookies));
    _dio.interceptors.add(_AuthInterceptor(this));
  }

  // ── Session ────────────────────────────────────────────────────────────

  /// Restores the previous session on cold start. Cheap no-op when the jar
  /// holds no cookies at all (fresh install).
  Future<bool> restoreSession() async {
    try {
      await init();
      // A persisted Bearer token counts as a session even without cookies.
      _accessToken ??= await TokenStore.instance.read();
      if (!await _hasSessionCookies() && _accessToken == null) {
        user = null;
        return false;
      }
      final res = await _dio.get<dynamic>('/api/auth/me');
      final me = _asMap(res.data)['user'];
      user = me is Map ? Map<String, dynamic>.from(me) : null;
      return user != null;
    } catch (_) {
      user = null;
      return false;
    }
  }

  Future<bool> _hasSessionCookies() async {
    final root = Uri.parse('$baseUrl/');
    if ((await _cookies.loadForRequest(root)).isNotEmpty) return true;
    // gs_rt is scoped to path=/api/auth, so ask with a matching path.
    final refresh = Uri.parse('$baseUrl/api/auth/refresh');
    return (await _cookies.loadForRequest(refresh)).isNotEmpty;
  }

  /// Exchanges the `gs_rt` cookie for a fresh `gs_at`. Concurrent 401s share
  /// a single in-flight refresh instead of stampeding the endpoint.
  Future<void> refreshSession() async {
    final inflight = _refreshing;
    if (inflight != null) return inflight;
    final future = _doRefresh();
    _refreshing = future;
    try {
      await future;
    } on DioException {
      user = null;
      _accessToken = null;
      // Drop the stale persisted token; a fresh login is required.
      await TokenStore.instance.clear();
      rethrow;
    } finally {
      _refreshing = null;
    }
  }

  Future<void> _doRefresh() async {
    await init();
    final res = await _dio.post<dynamic>('/api/auth/refresh');
    _acceptSession(res.data);
  }

  Future<void> logout() async {
    await init();
    try {
      await _dio.post<dynamic>('/api/auth/logout');
    } catch (_) {
      /* already gone — still clear locally */
    }
    user = null;
    _accessToken = null;
    try {
      await TokenStore.instance.clear();
    } catch (_) {
      /* best effort */
    }
    try {
      await _cookies.deleteAll();
    } catch (_) {
      /* best effort */
    }
  }

  // ── Auth endpoints ─────────────────────────────────────────────────────

  /// Returns the raw response so callers can branch on `requires2FA`.
  ///
  /// When the account has authenticator 2FA enabled, no session is issued:
  /// the response is `{status:'ok', requires2FA: true, challenge}` and the
  /// caller must finish with [twoFactorVerify] using `challenge`.
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    await init();
    try {
      final res = await _dio.post<dynamic>(
        '/api/auth/login',
        data: {'email': email.trim(), 'password': password},
      );
      final map = _asMap(res.data);
      // No `user`/`token` in the 2FA branch — don't touch local session.
      if (map['requires2FA'] == true) return map;
      return _acceptSession(map);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// Starts the email-verification flow. Session is issued by
  /// [verifyOtp], not here.
  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
  }) async {
    await init();
    try {
      final res = await _dio.post<dynamic>(
        '/api/auth/register',
        data: {
          'name': name.trim(),
          'email': email.trim(),
          'password': password,
        },
      );
      return _asMap(res.data);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  Future<Map<String, dynamic>> verifyOtp({
    required String email,
    required String otp,
  }) async {
    await init();
    try {
      final res = await _dio.post<dynamic>(
        '/api/auth/verify-otp',
        data: {'email': email.trim(), 'otp': otp.trim()},
      );
      return _acceptSession(res.data);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  // ── Two-factor authentication (authenticator app / TOTP) ───────────────
  //
  // Server side: `POST /api/auth/2fa/{setup,enable,disable,verify}`.
  // The 6-digit code is RFC 6238 TOTP (SHA-1, 30s period, ±1 step skew);
  // backup codes are single-use and burn on success.

  /// Whether the signed-in user has authenticator 2FA enabled
  /// (`totpEnabled` in the backend's `publicUser`).
  bool get twoFactorEnabled => user?['totpEnabled'] == true;

  /// `POST /api/auth/2fa/setup`. Stores an encrypted PENDING secret
  /// server-side; nothing is enforced until [twoFactorEnable] confirms a
  /// live code. Returns `{manualKey, otpauthUrl, qrDataUrl}` — `qrDataUrl`
  /// is a `data:image/png;base64,…` QR of `otpauthUrl`, `manualKey` the
  /// base32 secret for manual entry. Requires a session + server
  /// `TOTP_ENC_KEY` (else 500 "not configured").
  Future<Map<String, dynamic>> twoFactorSetup() async {
    await init();
    try {
      final res = await _dio.post<dynamic>('/api/auth/2fa/setup');
      return _asMap(res.data);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// `POST /api/auth/2fa/enable` with a live 6-digit `token`. Enables 2FA
  /// and returns the 10 single-use backup codes (shown ONCE; hashed at
  /// rest server-side). Server kills other sessions (`tokenVersion` bump)
  /// and re-issues THIS session — we keep the fresh Bearer token + cookies
  /// and mark `totpEnabled` locally.
  Future<List<String>> twoFactorEnable({required String token}) async {
    await init();
    try {
      final res = await _dio.post<dynamic>(
        '/api/auth/2fa/enable',
        data: {'token': token.trim()},
      );
      _acceptSession(res.data);
      _setLocalTwoFactor(true);
      await _refreshMeQuietly();
      final raw = _asMap(res.data)['backupCodes'];
      if (raw is! List) return const <String>[];
      return [for (final c in raw) c.toString()];
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// `POST /api/auth/2fa/disable`. Prove with a live authenticator `token`
  /// OR the account `password` (Google-only accounts have no password, so
  /// the code path is their way out). Server kills other sessions and
  /// re-issues THIS session; we keep the fresh Bearer token.
  Future<void> twoFactorDisable({String? token, String? password}) async {
    await init();
    final data = <String, dynamic>{};
    if (token != null && token.trim().isNotEmpty) data['token'] = token.trim();
    if (password != null && password.isNotEmpty) data['password'] = password;
    try {
      final res = await _dio.post<dynamic>('/api/auth/2fa/disable', data: data);
      _acceptSession(res.data);
      _setLocalTwoFactor(false);
      await _refreshMeQuietly();
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// `POST /api/auth/2fa/verify`. Finish a 2FA login: trade the 5-minute
  /// single-use `challenge` + live 6-digit `token` OR an unused
  /// `backupCode` (single-use, burns on success) for a full session.
  /// No session is required before this call; on success one is issued
  /// (`token` + cookies) and `user` is set. On `401` the message says why
  /// (`Invalid code…`, `Invalid backup code`, `Challenge expired…`).
  Future<Map<String, dynamic>> twoFactorVerify({
    required String challenge,
    String? token,
    String? backupCode,
  }) async {
    await init();
    final data = <String, dynamic>{'challenge': challenge};
    final code = token?.trim() ?? '';
    final backup = backupCode?.trim() ?? '';
    if (code.isNotEmpty) {
      data['token'] = code;
    } else if (backup.isNotEmpty) {
      data['backupCode'] = backup;
    }
    try {
      final res = await _dio.post<dynamic>('/api/auth/2fa/verify', data: data);
      return _acceptSession(res.data);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  void _setLocalTwoFactor(bool enabled) {
    final u = user;
    if (u != null) user = {...u, 'totpEnabled': enabled};
  }

  /// Best-effort reconcile with `/api/auth/me` after a server-side change;
  /// the local flag is already updated, so failure here is harmless.
  Future<void> _refreshMeQuietly() async {
    try {
      await refreshMe();
    } catch (_) {
      /* local flag already set; next /me refresh reconciles */
    }
  }

  Future<void> resendOtp({required String email}) async {
    await init();
    try {
      await _dio.post<dynamic>(
        '/api/auth/resend-otp',
        data: {'email': email.trim()},
      );
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// Refreshes the signed-in identity without touching the session cookie.
  Future<void> refreshMe() async {
    await init();
    final res = await _dio.get<dynamic>('/api/auth/me');
    final me = _asMap(res.data)['user'];
    if (me is Map) user = Map<String, dynamic>.from(me);
  }

  /// `PATCH /api/auth/me`. Updates only allowed fields; server re-validates
  /// (name ≤60; username 3–20 `[a-z0-9_-]`, unique → `409`; safe avatar;
  /// allowlisted gender; `hasOperators` rejects `$`). Returns updated user.
  Future<Map<String, dynamic>> updateProfile({
    String? name,
    String? username,
    String? avatar,
    Map<String, dynamic>? avatarConfig,
    String? collegeId,
    String? location,
    String? gender,
    bool clearGender = false,
  }) async {
    await init();
    final data = <String, dynamic>{};
    if (name != null) data['name'] = name.trim();
    if (username != null) data['username'] = username.trim().toLowerCase();
    if (avatar != null) data['avatar'] = avatar;
    if (avatarConfig != null) data['avatarConfig'] = avatarConfig;
    if (collegeId != null) data['collegeId'] = collegeId.trim().toLowerCase();
    if (location != null) data['location'] = location;
    if (clearGender) {
      data['gender'] = null;
    } else if (gender != null) {
      data['gender'] = gender;
    }
    try {
      final res = await _dio.patch<dynamic>('/api/auth/me', data: data);
      final updated = _asMap(res.data)['user'];
      if (updated is Map) user = Map<String, dynamic>.from(updated);
      return user ?? const <String, dynamic>{};
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// Creates a confession. Community may be empty for a profile post.
  /// Returns the short id used by `/confession/:id`.
  Future<String> createConfession({
    required String title,
    required String text,
    String? communityName,
    String? category,
    List<String>? tags,
  }) async {
    await init();
    try {
      final res = await _dio.post<dynamic>(
        '/confession',
        data: {
          'title': title.trim(),
          'text': text.trim(),
          'category': category ?? 'love',
          'tags': tags ?? const <String>[],
          'communityName': (communityName ?? '').trim(),
        },
      );
      final c = _asMap(_asMap(res.data)['confession']);
      return (c['shortId'] ?? c['id'] ?? '').toString();
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// `GET /api/communities` — names for the composer's community picker.
  Future<List<String>> fetchCommunities() async {
    await init();
    try {
      final res = await _dio.get<dynamic>('/api/communities');
      final raw = _asMap(res.data)['communities'];
      if (raw is! List) return const <String>[];
      return [for (final c in raw) (_asMap(c)['name']?.toString() ?? '').trim()]
        ..removeWhere((name) => name.isEmpty);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// Whether the signed-in user is already a member of a community.
  Future<bool> isMemberOfCommunity(String name) async {
    await init();
    try {
      final res = await _dio.get<dynamic>(
        '/api/communities/${Uri.encodeComponent(name)}',
      );
      final community = _asMap(_asMap(res.data)['community']);
      return community['joined'] == true;
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// Joins (or leaves) a community. Returns the server's `joined` flag.
  Future<bool> setCommunityMembership(String name, {required bool join}) async {
    await init();
    try {
      final res = await _dio.post<dynamic>(
        '/api/communities/${Uri.encodeComponent(name)}/${join ? 'join' : 'leave'}',
      );
      final community = _asMap(_asMap(res.data)['community']);
      return community['joined'] == true;
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  // ── Notifications ──────────────────────────────────────────────────────

  Future<NotificationPage> fetchNotifications({int limit = 30}) async {
    await init();
    try {
      final res = await _dio.get<dynamic>(
        '/api/notifications',
        queryParameters: {'limit': limit},
      );
      return NotificationPage.fromJson(_asMap(res.data));
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  Future<void> markAllNotificationsRead() async {
    await init();
    try {
      await _dio.post<dynamic>('/api/notifications/mark-all-read');
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  Future<void> markNotificationRead(String id) async {
    await init();
    try {
      await _dio.post<dynamic>('/api/notifications/$id/read');
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  // ── Feed / confessions ────────────────────────────────────────────────

  /// One page of `GET /feed`. Anonymous access is fine (`optionalAuth`).
  ///
  /// `sort` defaults to [FeedSort.best]; `seed` (1–64 `[A-Za-z0-9_-]`)
  /// keeps ordering stable across pages and reshuffles on reload; `seen`
  /// sinks already-painted ids (capped at 100, guide sends newest 60).
  /// `limit` is clamped 1–50, `page` 1–1000.
  Future<FeedPage> fetchFeed({
    int page = 1,
    int limit = 10,
    FeedSort sort = FeedSort.best,
    String? seed,
    List<String> seen = const [],
    String? community,
    String? communityName,
    String? category,
    String? collegeId,
  }) async {
    await init();
    try {
      final filterCommunity = community ?? communityName;
      final query = <String, dynamic>{
        'page': page.clamp(1, 1000),
        'limit': limit.clamp(1, 50),
        if (sort.wire != null) 'sort': sort.wire,
        if (seed != null && sanitizeFeedSeed(seed).isNotEmpty)
          'seed': sanitizeFeedSeed(seed),
        if (seen.isNotEmpty) 'seen': seen.take(100).join(','),
        if (_validCommunity(filterCommunity) != null)
          'community': _validCommunity(filterCommunity),
        if (category != null && category.trim().isNotEmpty && category != 'all')
          'category': category.trim(),
        if (collegeId != null && _collegeRe.hasMatch(collegeId.trim()))
          'collegeId': collegeId.trim().toLowerCase(),
      };
      final res = await _dio.get<dynamic>('/feed', queryParameters: query);
      return FeedPage.fromJson(_asMap(res.data));
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// `GET /feed/trending` — bare JSON array (top 10 velocity posts), NOT
  /// the `{confessions, total}` wrapper.
  Future<List<Confession>> fetchTrending() async {
    await init();
    try {
      final res = await _dio.get<dynamic>('/feed/trending');
      final raw = res.data;
      if (raw is! List) return const <Confession>[];
      return [
        for (final p in raw)
          if (p is Map) Confession.fromJson(Map<String, dynamic>.from(p)),
      ];
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// `POST /confession/:id/comment` with `{"text", "parentId"}`.
  /// `parentId == null` posts a top-level comment.
  Future<Confession?> addCommentThreaded(
    String id,
    String text, {
    String? parentId,
  }) => addComment(id, text, parentId: parentId);

  /// `GET /search?q=…` — minimum two characters server-side.
  /// The response has no paging envelope, so it reuses [FeedPage]'s defaults.
  Future<FeedPage> search(String query) async {
    await init();
    try {
      final res = await _dio.get<dynamic>(
        '/search',
        queryParameters: {'q': query.trim(), 'limit': 30},
      );
      return FeedPage.fromJson(_asMap(res.data));
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// The signed-in user's own posts, newest first. The backend resolves the
  /// owner from the session cookie, so no author id is trusted from the app.
  Future<FeedPage> fetchMyPosts({int limit = 50}) async {
    await init();
    try {
      final res = await _dio.get<dynamic>(
        '/api/me/posts',
        queryParameters: {'limit': limit},
      );
      return FeedPage.fromJson(_asMap(res.data));
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// `GET /confession/:id` — accepts the short id. Increments the view
  /// counter server-side, so only call it when opening the detail page.
  Future<Confession> fetchConfession(String id) async {
    await init();
    try {
      final res = await _dio.get<dynamic>('/confession/$id');
      return Confession.fromJson(_asMap(res.data));
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// Up/down/undo vote. `value`: 1 = like, -1 = dislike, 0 = clear.
  Future<({bool liked, bool disliked, int likes})> voteConfession(
    String id,
    int value,
  ) async {
    await init();
    try {
      final res = await _dio.post<dynamic>(
        '/confession/$id/like',
        data: {'value': value},
      );
      final m = _asMap(res.data);
      return (
        liked: m['liked'] == true,
        disliked: m['disliked'] == true,
        likes: (m['likes'] as num?)?.toInt() ?? 0,
      );
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// Posts a comment and returns the refreshed confession. Returns `null`
  /// when the server's burst throttle answers 202 and queues the comment.
  /// `parentId == null` posts a top-level comment (`{"parentId": null}`).
  Future<Confession?> addComment(String id, String text, {String? parentId}) async {
    await init();
    try {
      final res = await _dio.post<dynamic>(
        '/confession/$id/comment',
        data: {'text': text.trim(), 'parentId': parentId},
      );
      final map = _asMap(res.data);
      if (map['queued'] == true) return null;
      return Confession.fromJson(map);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  // ── Private-community invites (Android guide §4) ───────────────────────

  /// `GET /api/communities/invites/{token}` → preview.
  /// `404` invalid/expired/revoked, `410` already used up.
  Future<InvitePreview> invitePreview(String token) async {
    await init();
    try {
      final res = await _dio.get<dynamic>(
        '/api/communities/invites/${Uri.encodeComponent(token)}',
      );
      return InvitePreview.fromJson(_asMap(res.data));
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// `GET /api/communities/check-alias?community=…&alias=…` →
  /// `{available, valid}`. Client pre-checks 3–20 `[a-z0-9_-]`; server re-checks.
  Future<AliasAvailability> checkAlias(String community, String alias) async {
    await init();
    try {
      final res = await _dio.get<dynamic>(
        '/api/communities/check-alias',
        queryParameters: {
          'community': community.trim().toLowerCase(),
          'alias': AliasRules.normalize(alias),
        },
      );
      return AliasAvailability.fromJson(_asMap(res.data));
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// `POST /api/communities/invites/{token}/redeem` `{"alias": "..."}`.
  /// `200` `{community}` with `alias` + `joined:true`; `409` alias taken;
  /// `403` expired/used/revoked/full. The raw token is never re-displayed.
  Future<RedeemResult> redeemInvite(String token, String alias) async {
    await init();
    try {
      final res = await _dio.post<dynamic>(
        '/api/communities/invites/${Uri.encodeComponent(token)}/redeem',
        data: {'alias': AliasRules.normalize(alias)},
      );
      return RedeemResult.fromJson(_asMap(res.data));
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  // Owner-only endpoints (community.ownerId == current user; server re-checks).

  /// `POST /api/communities/{id}/invites` `{mode, expiresInHours, label}`.
  /// Returns `{invite, token}` — show + copy the link immediately.
  Future<CreatedInvite> createInvite(
    String communityId, {
    InviteMode mode = InviteMode.single,
    int expiresInHours = InviteExpiry.defaultHours,
    String label = '',
  }) async {
    await init();
    assert(InviteExpiry.allowedHours.contains(expiresInHours));
    try {
      final res = await _dio.post<dynamic>(
        '/api/communities/${Uri.encodeComponent(communityId)}/invites',
        data: {
          'mode': mode.wire,
          'expiresInHours': expiresInHours,
          'label': label,
        },
      );
      return CreatedInvite.fromJson(_asMap(res.data));
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// `GET /api/communities/{id}/invites`.
  Future<List<InviteInfo>> listInvites(String communityId) async {
    await init();
    try {
      final res = await _dio.get<dynamic>(
        '/api/communities/${Uri.encodeComponent(communityId)}/invites',
      );
      final raw = _asMap(res.data)['invites'];
      if (raw is! List) return const <InviteInfo>[];
      return [
        for (final i in raw)
          if (i is Map) InviteInfo.fromJson(Map<String, dynamic>.from(i)),
      ];
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// `DELETE /api/communities/{id}/invites/{inviteId}`.
  Future<void> deleteInvite(String communityId, String inviteId) async {
    await init();
    try {
      await _dio.delete<dynamic>(
        '/api/communities/${Uri.encodeComponent(communityId)}/invites/${Uri.encodeComponent(inviteId)}',
      );
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// `GET /api/communities/{id}/members`. Aliases only — no account names.
  Future<List<CommunityMember>> listMembers(String communityId) async {
    await init();
    try {
      final res = await _dio.get<dynamic>(
        '/api/communities/${Uri.encodeComponent(communityId)}/members',
      );
      final raw = _asMap(res.data)['members'];
      if (raw is! List) return const <CommunityMember>[];
      return [
        for (final m in raw)
          if (m is Map) CommunityMember.fromJson(Map<String, dynamic>.from(m)),
      ];
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// `PATCH /api/communities/{id}/members/{userId}` `{alias}`.
  Future<void> updateMemberAlias(
    String communityId,
    String userId,
    String alias,
  ) async {
    await init();
    try {
      await _dio.patch<dynamic>(
        '/api/communities/${Uri.encodeComponent(communityId)}/members/${Uri.encodeComponent(userId)}',
        data: {'alias': AliasRules.normalize(alias)},
      );
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// Cheap reachability probe — also proves the app package was recognised.
  Future<bool> checkConnection() async {
    try {
      await init();
      final res = await _dio.get<dynamic>('/app-status');
      return _asMap(res.data)['connected'] == true;
    } catch (_) {
      return false;
    }
  }

  // ── Helpers ───────────────────────────────────────────────────────────

  static final RegExp _collegeRe = RegExp(r'^[a-z0-9_-]{1,50}$', caseSensitive: false);
  static final RegExp _communityRe = RegExp(r'^[a-z0-9_]{3,21}$', caseSensitive: false);

  /// Valid community filter `[a-z0-9_]{3,21}`, lower-cased; null otherwise.
  static String? _validCommunity(String? name) {
    final c = name?.trim().toLowerCase() ?? '';
    if (c.isEmpty || !_communityRe.hasMatch(c)) return null;
    return c;
  }

  Map<String, dynamic> _acceptSession(dynamic data) {
    final map = _asMap(data);
    final u = map['user'];
    if (u is Map) user = Map<String, dynamic>.from(u);
    // Backwards-compat Bearer token in body (Android guide §1).
    final token = map['token'];
    if (token is String && token.isNotEmpty) {
      _accessToken = token;
      // Fire-and-forget persist; failures fall back to memory + cookies.
      TokenStore.instance.write(token);
    }
    return map;
  }

  static Map<String, dynamic> _asMap(dynamic data) =>
      data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};

  static ApiException _toApiException(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return ApiException(
          "Can't reach the server. Check your connection and API address.",
          statusCode: 0,
        );
      default:
        break;
    }

    final data = e.response?.data;
    var message = 'Something went wrong. Please try again.';
    String? code;
    int? retryAfter;
    if (data is Map) {
      final m = data['message'];
      if (m is String && m.isNotEmpty) message = m;
      final c = data['code'];
      if (c is String) code = c;
      final r = data['retryAfter'] ?? data['retry_after'];
      if (r is num) {
        retryAfter = r.toInt();
      } else if (r is String) {
        retryAfter = int.tryParse(r);
      }
    } else if (data is String && data.isNotEmpty) {
      message = data;
    }
    return ApiException(
      message,
      statusCode: e.response?.statusCode,
      code: code,
      retryAfter: retryAfter,
    );
  }
}

/// Tags every request with the app package and retries once after a silent
/// refresh whenever the short-lived access cookie has expired.
class _AuthInterceptor extends Interceptor {
  _AuthInterceptor(this.api);

  final ApiService api;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    // X-App-Package covers cookie-only CSRF; Bearer-only requests bypass
    // CSRF checks (Android guide §1). Never log the token.
    options.headers['X-App-Package'] = appPackageName;
    final token = api._accessToken;
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    super.onRequest(options, handler);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    final path = options.uri.path;
    final alreadyRetried = options.extra['authRetried'] == true;

    // Refresh only for real sessions: never for the auth flow itself
    // (a 401 from /login means bad credentials, not an expired cookie).
    // EXCEPTION: the session-required 2FA endpoints — a 401 there can mean
    // an expired access token, not a bad second factor. `/2fa/verify` is
    // NOT excepted: its 401s are bad codes/challenges and it needs no
    // session, so retrying it after a refresh would replay a bad code.
    const session2fa = [
      '/api/auth/2fa/setup',
      '/api/auth/2fa/enable',
      '/api/auth/2fa/disable',
    ];
    final isAuthFlow = path.startsWith('/api/auth/') &&
        !path.endsWith('/me') &&
        !session2fa.contains(path);
    final canRefresh =
        err.response?.statusCode == 401 && !alreadyRetried && !isAuthFlow;

    if (canRefresh) {
      try {
        await api.refreshSession();
        options.extra['authRetried'] = true;
        final res = await api._dio.fetch<dynamic>(options);
        handler.resolve(res);
        return;
      } on DioException catch (e) {
        handler.next(e);
        return;
      } catch (_) {
        /* fall through to the original error */
      }
    }
    handler.next(err);
  }
}

// ── Feed seed helpers (Android guide §2) ────────────────────────────────

final RegExp _seedAllowed = RegExp(r'[A-Za-z0-9_-]');
final Random _seedRandom = Random.secure();

/// Keeps only `[A-Za-z0-9_-]`, capped at 64 chars.
String sanitizeFeedSeed(String seed) {
  final cleaned = seed.split('').where(_seedAllowed.hasMatch).join();
  return cleaned.length > 64 ? cleaned.substring(0, 64) : cleaned;
}

/// Fresh per-session seed: 22 random `[A-Za-z0-9_-]` chars (132 bits).
String newFeedSeed() {
  const alphabet =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-';
  return String.fromCharCodes([
    for (var i = 0; i < 22; i++) alphabet.codeUnitAt(_seedRandom.nextInt(alphabet.length)),
  ]);
}
