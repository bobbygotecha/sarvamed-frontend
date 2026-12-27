import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/api/api_client.dart';
import '../core/api/http_api.dart';
import '../core/data/api_exception.dart';

/// One server-sent event: `order` ({orderId, event}) or `notification`.
class PartnerEvent {
  const PartnerEvent(this.name, this.data);
  final String name;
  final Map<String, dynamic> data;

  /// The order it is about, if any.
  String? get orderId {
    final v = data['orderId'] ?? (data['data'] is Map ? (data['data'] as Map)['orderId'] : null);
    return v == null ? null : '$v';
  }
}

/// Keeps `GET /events` open and turns it into a stream of [PartnerEvent].
///
/// Reconnects with a growing pause after a dropped connection and sends
/// `Last-Event-ID` so missed notifications come again. When the server has
/// no live events for this role (404 or 403) it stops trying: the screens
/// refresh on a timer anyway.
class LiveEvents {
  LiveEvents({required this.baseUrl, required this.auth, required this.api, http.Client Function()? client})
      : _client = client ?? http.Client.new {
    _controller = StreamController<PartnerEvent>.broadcast(onListen: _start);
  }

  final String baseUrl;
  final SessionAccess auth;

  /// Used to renew the access token when the stream is refused with 401.
  final ApiClient api;
  final http.Client Function() _client;
  late final StreamController<PartnerEvent> _controller;
  http.Client? _open;
  String? _lastId;
  bool _closed = false;
  bool _started = false;

  Stream<PartnerEvent> get stream => _controller.stream;

  void _start() {
    if (_started) return;
    _started = true;
    unawaited(_run());
  }

  Future<void> _run() async {
    var pause = const Duration(seconds: 2);
    while (!_closed) {
      final status = await _once();
      if (_closed) return;
      if (status == 404 || status == 403) return; // no live events here
      if (status == 401) {
        try {
          await api.send('GET', '/me'); // renews the token
        } on ApiException {
          // offline or signed out: try again after the pause
        }
      }
      if (status == 200) pause = const Duration(seconds: 2);
      await Future<void>.delayed(pause);
      pause = pause * 2 > const Duration(minutes: 1) ? const Duration(minutes: 1) : pause * 2;
    }
  }

  /// One connection; returns its HTTP status (0 when it could not connect).
  Future<int> _once() async {
    final token = auth.session?.accessToken;
    if (token == null) return 401;
    final client = _client();
    _open = client;
    try {
      final req = http.Request('GET', Uri.parse('$baseUrl/events'))
        ..headers['Accept'] = 'text/event-stream'
        ..headers['Authorization'] = 'Bearer $token'; // i18n: keep
      if (_lastId != null) req.headers['Last-Event-ID'] = _lastId!;
      final res = await client.send(req);
      if (res.statusCode != 200) return res.statusCode;
      var name = '';
      final data = StringBuffer();
      await for (final line in res.stream.transform(utf8.decoder).transform(const LineSplitter())) {
        if (_closed) break;
        if (line.isEmpty) {
          if (name.isNotEmpty) _emit(name, data.toString());
          name = '';
          data.clear();
        } else if (line.startsWith('event:')) {
          name = line.substring(6).trim();
        } else if (line.startsWith('data:')) {
          data.write(line.substring(5).trim());
        } else if (line.startsWith('id:')) {
          _lastId = line.substring(3).trim();
        }
      }
      return 200;
    } catch (_) {
      return 0;
    } finally {
      client.close();
      if (identical(_open, client)) _open = null;
    }
  }

  void _emit(String name, String raw) {
    Map<String, dynamic> data = const {};
    try {
      final j = jsonDecode(raw);
      if (j is Map) data = Map<String, dynamic>.from(j);
    } catch (_) {}
    if (!_controller.isClosed) _controller.add(PartnerEvent(name, data));
  }

  void close() {
    _closed = true;
    _open?.close();
    _controller.close();
  }
}
