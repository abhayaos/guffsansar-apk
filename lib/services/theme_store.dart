import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// The appearance choices shown in Settings → Appearance.
enum ThemeChoice {
  /// "light theme".
  lightTheme('light theme', ThemeMode.light, Icons.light_mode),

  /// "dark theme".
  darkTheme('dark theme', ThemeMode.dark, Icons.dark_mode),

  /// "system default" — follow the OS light/dark setting.
  systemDefault('system default', ThemeMode.system, Icons.brightness_auto);

  const ThemeChoice(this.label, this.mode, this.icon);

  /// Exact label shown in Settings.
  final String label;

  /// Mapped `MaterialApp.themeMode`.
  final ThemeMode mode;

  /// Leading icon for the option row.
  final IconData icon;

  /// Parses a persisted [name]; unknown values fall back to [darkTheme].
  static ThemeChoice fromName(String? name) {
    for (final c in ThemeChoice.values) {
      if (c.name == name) return c;
    }
    // Back-compat with earlier in-memory names.
    switch (name) {
      case 'light':
      case 'lightTheme':
        return ThemeChoice.lightTheme;
      case 'dark':
      case 'darkMode':
        return ThemeChoice.darkTheme;
      case 'autoDark':
      case 'system':
        return ThemeChoice.systemDefault;
    }
    return ThemeChoice.darkTheme;
  }
}

/// Selected appearance. Defaults to [ThemeChoice.darkTheme]; the choice is
/// applied live, and only written to disk when [save] is called (the Settings
/// "Save" button).
class ThemeStore extends ChangeNotifier {
  ThemeStore._();

  static final ThemeStore instance = ThemeStore._();

  static const String _fileName = '.theme_choice';

  ThemeChoice _choice = ThemeChoice.darkTheme;

  /// Test hook: resolves the directory to persist into. When null, the
  /// platform `path_provider` is used; when it yields null, memory-only.
  @visibleForTesting
  Future<Directory?> Function()? dirProvider;

  ThemeChoice get choice => _choice;

  ThemeMode get themeMode => _choice.mode;

  /// Applies [choice] in memory immediately (live preview). Call [save] to
  /// persist it across restarts.
  void select(ThemeChoice choice) {
    if (_choice == choice) return;
    _choice = choice;
    notifyListeners();
  }

  /// Restores the persisted choice. Safe to call once at startup; memory-only
  /// on web or when storage is unavailable.
  Future<void> load() async {
    if (kIsWeb) return;
    try {
      final dir = await _supportDir();
      if (dir == null) return;
      final file = File('${dir.path}/$_fileName');
      if (!await file.exists()) return;
      final raw = (await file.readAsString()).trim();
      if (raw.isEmpty) return;
      final restored = ThemeChoice.fromName(raw);
      if (restored != _choice) {
        _choice = restored;
        notifyListeners();
      }
    } catch (_) {
      // Corrupt/missing storage simply keeps the default.
    }
  }

  /// Persists the current choice. No-op on web or when storage is unavailable;
  /// the in-memory choice still applies for this session.
  Future<void> save() async {
    if (kIsWeb) return;
    try {
      final dir = await _supportDir();
      if (dir == null) return;
      await dir.create(recursive: true);
      final file = File('${dir.path}/$_fileName');
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(_choice.name, flush: true);
      await tmp.rename(file.path);
    } catch (_) {
      // In-memory choice still works for this session.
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
