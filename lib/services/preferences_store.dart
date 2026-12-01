import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Locally-persisted Settings → Preferences toggles.
///
/// These are client-side preferences (no server round-trip). Changes are
/// staged in Settings and written to disk only when [save] is called (the
/// Settings "Save" button).
class PreferencesStore extends ChangeNotifier {
  PreferencesStore._();

  static final PreferencesStore instance = PreferencesStore._();

  static const String _fileName = '.preferences.json';

  bool _notifications = true;
  bool _hideMature = true;
  bool _compactFeed = false;

  /// Test hook: resolves the directory to persist into. When null, the
  /// platform `path_provider` is used; when it yields null, memory-only.
  @visibleForTesting
  Future<Directory?> Function()? dirProvider;

  bool get notifications => _notifications;
  bool get hideMature => _hideMature;
  bool get compactFeed => _compactFeed;

  void setNotifications(bool v) => _set(() => _notifications = v);
  void setHideMature(bool v) => _set(() => _hideMature = v);
  void setCompactFeed(bool v) => _set(() => _compactFeed = v);

  void _set(void Function() apply) {
    apply();
    notifyListeners();
  }

  /// Restores persisted values. Safe to call once at startup; memory-only on
  /// web or when storage is unavailable.
  Future<void> load() async {
    if (kIsWeb) return;
    try {
      final dir = await _supportDir();
      if (dir == null) return;
      final file = File('${dir.path}/$_fileName');
      if (!await file.exists()) return;
      final raw = await file.readAsString();
      if (raw.isEmpty) return;
      final map = jsonDecode(raw);
      if (map is! Map) return;
      _notifications = map['notifications'] is bool ? map['notifications'] as bool : _notifications;
      _hideMature = map['hideMature'] is bool ? map['hideMature'] as bool : _hideMature;
      _compactFeed = map['compactFeed'] is bool ? map['compactFeed'] as bool : _compactFeed;
      notifyListeners();
    } catch (_) {
      // Corrupt/missing storage simply keeps defaults.
    }
  }

  /// Persists current values. No-op on web or when storage is unavailable;
  /// in-memory values still apply for this session.
  Future<void> save() async {
    if (kIsWeb) return;
    try {
      final dir = await _supportDir();
      if (dir == null) return;
      await dir.create(recursive: true);
      final file = File('${dir.path}/$_fileName');
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(
        jsonEncode({
          'notifications': _notifications,
          'hideMature': _hideMature,
          'compactFeed': _compactFeed,
        }),
        flush: true,
      );
      await tmp.rename(file.path);
    } catch (_) {
      // In-memory values still work for this session.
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
}
