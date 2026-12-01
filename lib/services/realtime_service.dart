import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'api_service.dart';

/// One realtime message from the backend raw-WebSocket endpoint
/// (`ws(s)://host/realtime`). This is a raw WS server, NOT socket.io.
class RealtimeEvent {
  const RealtimeEvent({required this.type, this.room, this.raw = const <String, dynamic>{}});

  /// e.g. `post:new`, `post:delete`, `comment:new`, `sub:ack`, `rtc:hello`.
  final String type;

  /// Room the event was published to (`feed`, `g:<name>`, `c:<id>`, `u:<id>`).
  final String? room;

  /// Full decoded payload.
  final Map<String, dynamic> raw;
}

/// Subscribes to realtime rooms. Rooms (Android guide §5):
/// `feed`, `g:<name>`, `c:<id>`, `dm:<id>`, or `u:<id>`.
///
/// `u:<id>` requires auth (Bearer token) and is the **only** channel that
/// receives new *private* community posts. Subscribe to
/// `u:<your userId>` for a "new posts" pill. Private content received
/// here is never persisted to disk.
class RealtimeService {
  RealtimeService({String? baseUrl}) : baseUrl = baseUrl ?? ApiService.baseUrl;

  final String baseUrl;

  WebSocket? _ws;
  final _controller = StreamController<RealtimeEvent>.broadcast();
  final List<String> _rooms = [];
  String? _token;
  bool _disposed = false;

  /// Broadcast stream of decoded events.
  Stream<RealtimeEvent> get events => _controller.stream;

  /// New-post events only (`post:new`), for a "new posts" pill.
  Stream<RealtimeEvent> get newPosts =>
      events.where((e) => e.type == 'post:new');

  bool get isConnected => _ws != null;

  /// Connects (if needed), sends `{type:'auth', token}`, subscribes to
  /// [rooms]. Safe to call repeatedly; adds rooms incrementally.
  Future<void> connect({String? token, List<String> rooms = const []}) async {
    if (kIsWeb) return; // dart:io WebSocket unavailable on web
    if (_disposed) return;
    _token = token;
    _rooms
      ..clear()
      ..addAll(rooms);
    await _open();
  }

  Future<void> _open() async {
    if (kIsWeb || _disposed) return;
    await _ws?.close();
    _ws = null;
    try {
      final ws = await WebSocket.connect(_wsUrl);
      _ws = ws;
      // Authenticate for private u:<id> rooms; token never logged.
      final token = _token;
      if (token != null && token.isNotEmpty) {
        ws.add(jsonEncode({'type': 'auth', 'token': token}));
      }
      if (_rooms.isNotEmpty) {
        ws.add(jsonEncode({'type': 'sub', 'rooms': _rooms}));
      }
      ws.listen(
        _onData,
        onDone: _onClose,
        onError: (_) => _onClose(),
        cancelOnError: false,
      );
    } catch (_) {
      // Realtime is best-effort; REST remains the source of truth.
      _ws = null;
    }
  }

  void _onData(dynamic data) {
    if (data is! String) return;
    try {
      final decoded = jsonDecode(data);
      if (decoded is! Map) return;
      final map = Map<String, dynamic>.from(decoded);
      _controller.add(
        RealtimeEvent(
          type: (map['type'] ?? '').toString(),
          room: map['room']?.toString(),
          raw: map,
        ),
      );
    } catch (_) {
      // ignore non-JSON frames
    }
  }

  void _onClose() {
    _ws = null;
  }

  /// Subscribe to additional rooms on the live socket.
  void subscribe(List<String> rooms) {
    _rooms.addAll(rooms.where((r) => !_rooms.contains(r)));
    _ws?.add(jsonEncode({'type': 'sub', 'rooms': rooms}));
  }

  void unsubscribe(List<String> rooms) {
    _rooms.removeWhere(rooms.contains);
    _ws?.add(jsonEncode({'type': 'unsub', 'rooms': rooms}));
  }

  String get _wsUrl {
    var base = baseUrl.trim();
    if (base.endsWith('/')) base = base.substring(0, base.length - 1);
    if (base.startsWith('https://')) {
      base = 'wss://${base.substring('https://'.length)}';
    } else if (base.startsWith('http://')) {
      base = 'ws://${base.substring('http://'.length)}';
    } else if (!base.startsWith('ws://') && !base.startsWith('wss://')) {
      base = 'ws://$base';
    }
    return '$base/realtime';
  }

  Future<void> dispose() async {
    _disposed = true;
    await _ws?.close();
    _ws = null;
    await _controller.close();
  }
}
