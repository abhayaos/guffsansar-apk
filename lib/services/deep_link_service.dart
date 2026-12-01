import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Receives Android App Links / deep links from the native shell.
///
/// Deep-link format (guide §4): `https://<app-host>/invite/<24-char-token>`
/// (the same path the web app uses); extract the last path segment.
/// Legacy `?invite=<token>` community URLs are redirected to `/invite/<token>`.
///
/// Android side delivers the raw `Intent` data string over a `MethodChannel`;
/// `onNewIntent` is forwarded while the app is running.
class DeepLinkService {
  DeepLinkService._();

  static final DeepLinkService instance = DeepLinkService._();

  /// Must match `MainActivity.kt`.
  static const MethodChannel channel = MethodChannel('com.guffsansar.app/deeplink');

  final StreamController<String> _links = StreamController<String>.broadcast();
  String? _initialLink;
  bool _initialized = false;

  /// Stream of raw incoming URLs.
  Stream<String> get links => _links.stream;

  /// Extracted invite tokens (`/invite/<token>` or `?invite=<token>`).
  Stream<String> get inviteTokens =>
      links.map(extractInviteToken).where((t) => t != null).cast<String>();

  /// Initial link at cold start, if any.
  Future<String?> initialLink() async {
    if (kIsWeb) return null;
    if (_initialized) return _initialLink;
    _initialized = true;
    try {
      _initialLink = await channel.invokeMethod<String>('getInitialLink');
    } catch (_) {
      _initialLink = null;
    }
    return _initialLink;
  }

  /// Wire native `onNewIntent` forwarding. Call once.
  void startListening() {
    if (kIsWeb) return;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'onNewIntent' && call.arguments is String) {
        _links.add(call.arguments as String);
      }
      return null;
    });
  }

  /// `https://<host>/invite/<token>`, `/invite/<token>`, or legacy
  /// `?invite=<token>` → raw token; null when not an invite link.
  static String? extractInviteToken(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;
    Uri? uri = Uri.tryParse(trimmed);
    // Bare `/invite/<token>` or `invite/<token>` forms.
    uri ??= Uri.tryParse('https://app.local/$trimmed');
    if (uri == null) return null;

    final queryToken = uri.queryParameters['invite'] ?? uri.queryParameters['inviteToken'];
    if (queryToken != null && queryToken.isNotEmpty) return queryToken;

    final path = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    // Custom scheme `guffsansar://invite/<token>` puts `invite` in the host.
    final segments = <String>[
      if (uri.host.isNotEmpty && uri.host != 'app.local') uri.host,
      ...path,
    ];
    for (var i = 0; i < segments.length - 1; i++) {
      if (segments[i].toLowerCase() == 'invite') {
        final token = segments[i + 1];
        if (token.isNotEmpty) return token;
      }
    }
    return null;
  }
}

/// Named route helpers.
class AppRoutes {
  const AppRoutes._();

  static const String invite = 'invite'; // `/invite/<token>`

  /// Route name for an invite token.
  static String inviteRoute(String token) => '/invite/${Uri.encodeComponent(token)}';
}
