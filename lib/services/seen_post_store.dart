import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Client-side "already seen" tracking for the `seen` feed parameter.
///
/// The Android guide asks for a local capped ring buffer with a 24h TTL:
/// ids the user has already painted sink instead of repeating at the top,
/// and the newest [sendLimit] ids are sent back as `seen`. Capacity is
/// [maxEntries]; anything older than [ttl] is dropped.
///
/// **Privacy:** entries that belong to *private* communities are kept in
/// memory only and are never written to disk. The on-disk file only ever
/// contains opaque post ids for public content; no titles, bodies, author
/// names or private-community data are stored here.
class SeenPostStore {
  SeenPostStore._();

  static final SeenPostStore instance = SeenPostStore._();

  /// Ring-buffer capacity.
  static const int maxEntries = 100;

  /// How many ids are sent back in the `seen` query param (server cap 100;
  /// guide says send the newest 60).
  static const int sendLimit = 60;

  /// Entries older than this are pruned.
  static const Duration ttl = Duration(hours: 24);

  /// Test hook: directory to persist into; memory-only when null/web.
  @visibleForTesting
  Future<Directory?> Function()? dirProvider;

  final List<_SeenEntry> _entries = [];
  bool _loaded = false;
  Future<void> _pending = Future<void>.value();

  /// Records that [shortId] was painted/opened. Blank ids are ignored.
  /// Private-community posts are tracked in memory only.
  Future<void> markSeen(
    String shortId, {
    bool privateCommunity = false,
    DateTime? at,
  }) async {
    final id = shortId.trim();
    if (id.isEmpty) return;
    await _ensureLoaded();
    // Serialize writes so concurrent marks can't clobber the file.
    _pending = _pending.then((_) async {
      _entries.removeWhere((e) => e.id == id);
      _entries.add(
        _SeenEntry(id: id, atMs: (at ?? DateTime.now()).millisecondsSinceEpoch, private: privateCommunity),
      );
      _prune();
      if (_entries.length > maxEntries) {
        _entries.removeRange(0, _entries.length - maxEntries);
      }
      await _flush();
    });
    return _pending;
  }

  /// The ids to send as `seen`, newest first, at most [sendLimit]. Ids are
  /// opaque post ids; private-community entries are included so those posts
  /// sink too, but they are never persisted to disk.
  List<String> recentForRequest({int limit = sendLimit}) {
    _prune();
    final out = <String>[];
    for (var i = _entries.length - 1; i >= 0 && out.length < limit; i--) {
      out.add(_entries[i].id);
    }
    return out;
  }

  /// Comma-separated `seen` value, or null when empty.
  String? seenQueryValue({int limit = sendLimit}) {
    final ids = recentForRequest(limit: limit);
    return ids.isEmpty ? null : ids.join(',');
  }

  /// Currently known ids (newest last), for local de-duplication.
  Set<String> get knownIds {
    _prune();
    return {for (final e in _entries) e.id};
  }

  Future<void> clear() async {
    await _ensureLoaded();
    _pending = _pending.then((_) async {
      _entries.clear();
      await _flush();
    });
    return _pending;
  }

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    if (kIsWeb) return;
    try {
      final dir = await _supportDir();
      if (dir == null) return;
      final file = File('${dir.path}/.seen_posts.json');
      if (!await file.exists()) return;
      final raw = await file.readAsString();
      if (raw.isEmpty) return;
      final list = jsonDecode(raw);
      if (list is! List) return;
      for (final item in list) {
        if (item is! Map) continue;
        final id = item['id']?.toString() ?? '';
        final atMs = (item['at'] as num?)?.toInt() ?? 0;
        if (id.isEmpty || atMs <= 0) continue;
        // Only public entries are ever persisted; private stays memory-only.
        _entries.add(_SeenEntry(id: id, atMs: atMs, private: false));
      }
      _prune();
    } catch (_) {
      // Corrupt cache simply starts empty.
    }
  }

  Future<void> _flush() async {
    if (kIsWeb) return;
    try {
      final dir = await _supportDir();
      if (dir == null) return;
      await dir.create(recursive: true);
      final file = File('${dir.path}/.seen_posts.json');
      final persisted = [
        for (final e in _entries.where((e) => !e.private))
          {'id': e.id, 'at': e.atMs},
      ];
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode(persisted), flush: true);
      await tmp.rename(file.path);
    } catch (_) {
      // In-memory buffer still works for this session.
    }
  }

  Future<Directory?> _supportDir() async {
    try {
      final provider = dirProvider ?? getApplicationDocumentsDirectory;
      return await provider().timeout(const Duration(seconds: 3));
    } catch (_) {
      return null;
    }
  }

  void _prune() {
    final cutoff = DateTime.now().millisecondsSinceEpoch - ttl.inMilliseconds;
    _entries.removeWhere((e) => e.atMs < cutoff);
    // Keep insertion order (newest appended last); don't re-sort — many
    // entries can share a millisecond and List.sort isn't stable.
  }
}

class _SeenEntry {
  _SeenEntry({required this.id, required this.atMs, required this.private});

  final String id;
  final int atMs;

  /// Belongs to a private community — never persisted, never echoed back.
  final bool private;
}
