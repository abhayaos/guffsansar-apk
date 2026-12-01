import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Persistent storage for the short-lived Bearer access token.
///
/// The token is written to a file inside the app's private documents
/// directory (app-sandboxed on Android), never logged, and never sent
/// anywhere but the configured API base URL. On web it lives in memory
/// only; the persistent HttpOnly session cookie still applies there.
///
/// The refresh cookie (`gs_rt`) and anonymous view cookie (`gs_vid`) are
/// NOT handled here — they stay in the persistent `CookieJar` managed by
/// `ApiService`, exactly as the Android guide requires.
class TokenStore {
  TokenStore._();

  static final TokenStore instance = TokenStore._();

  /// Test hook: resolves the directory to persist into. When null, the
  /// platform `path_provider` is used; when it yields null, memory-only.
  @visibleForTesting
  Future<Directory?> Function()? dirProvider;

  String? _memoryToken;
  File? _file;
  Future<void>? _initFuture;

  /// Reads the persisted token. Safe to call repeatedly.
  Future<String?> read() async {
    await _ensureLoaded();
    return _memoryToken;
  }

  /// Stores (and persists) a new access token.
  Future<void> write(String token) async {
    await _ensureLoaded();
    _memoryToken = token;
    await _flush();
  }

  /// Clears the token (logout / forced re-login).
  Future<void> clear() async {
    await _ensureLoaded();
    _memoryToken = null;
    await _flush();
  }

  Future<void> _ensureLoaded() async {
    _initFuture ??= _load();
    await _initFuture;
  }

  Future<void> _load() async {
    _memoryToken = null;
    if (kIsWeb) return;
    try {
      final dir = await _supportDir();
      if (dir == null) return;
      _file = File('${dir.path}/.session/access_token');
      if (await _file!.exists()) {
        final raw = await _file!.readAsString();
        final map = raw.isEmpty
            ? const <String, dynamic>{}
            : jsonDecode(raw) as Map<String, dynamic>;
        final token = map['token'];
        _memoryToken = token is String && token.isNotEmpty ? token : null;
      }
    } catch (_) {
      // Corrupt/missing storage simply means "no token yet".
      _memoryToken = null;
    }
  }

  Future<void> _flush() async {
    final file = _file;
    if (kIsWeb || file == null) return;
    try {
      if (_memoryToken == null) {
        if (await file.exists()) await file.delete();
        return;
      }
      await file.parent.create(recursive: true);
      // Atomic write so a crash can't leave a truncated token behind.
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode({'token': _memoryToken}), flush: true);
      await tmp.rename(file.path);
    } catch (_) {
      // In-memory token still works for this process.
    }
  }

  Future<Directory?> _supportDir() async {
    // Resolved lazily so unit tests without a platform channel simply
    // fall back to memory-only storage. Time-boxed like ApiService's
    // cookie-jar probe.
    try {
      final provider = dirProvider ?? getApplicationDocumentsDirectory;
      return await provider().timeout(const Duration(seconds: 3));
    } catch (_) {
      return null;
    }
  }
}
