import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;
import 'dart:math' show Random;

import 'package:http/http.dart' as http;

import '../../features/auth/auth_repository.dart';
import '../data/api_exception.dart';
import '../i18n.dart';
import 'api_client.dart';
import 'server_compat.dart';

/// What [HttpApi] needs to know about the signed-in person.
abstract interface class SessionAccess {
  AuthSession? get session;

  /// A refresh returned new tokens; keep them.
  Future<void> refreshed(AuthSession session);

  /// The refresh token was refused: the person must sign in again.
  Future<void> expired();
}

/// The real SarvaMed API over HTTPS.
///
/// * Unwraps the contract's `{ "data": … }` envelope so screens see the same
///   shapes as from FakeApi (lists become `{ "items": […], "page", "total" }`).
/// * Sends the access token; on a 401 it refreshes once and retries.
/// * Turns error bodies into [ApiException] and lost connections into the
///   `network` code, which screens show as the offline message.
class HttpApi extends ApiClient {
  HttpApi({
    required this.baseUrl,
    required this.auth,
    required this.deviceId,
        http.Client? client,
    this.timeout = const Duration(seconds: 20),
    this.compat = true,
  }) : _http = client ?? http.Client();

  final String baseUrl;
  final SessionAccess auth;
  final String deviceId;
  final Duration timeout;

  /// Translate between the live server's field names and the contract's
  /// ([ServerCompat]). Off in tests that check the raw contract.
  final bool compat;
  final http.Client _http;
  Future<bool>? _refreshing;

  @override
  Future<Object?> send(String method, String path, {Map<String, Object?>? query, Object? body, bool authed = true}) async {
    final out = await _send(method, path, query: query, body: compat ? ServerCompat.request(method, path, body) : body, authed: authed);
    if (!compat) return out;
    final data = ServerCompat.response(method, path, out, query: query, origin: Uri.parse(baseUrl).origin);
    return _familyHealth(method, path, body, data);
  }

  Future<Object?> _send(String method, String path, {Map<String, Object?>? query, Object? body, bool authed = true}) async {
    // One key per action: the retry after a token refresh reuses it, so the
    // server never places the same order or payment twice.
    // A caller that retries an action itself (the rider's offline outbox)
    // gives its own key with [withIdempotencyKey].
    final key = method.toUpperCase() == 'POST' ? (Zone.current[kIdempotencyKeyZone] as String? ?? newIdempotencyKey()) : null;
    // Refresh a little before the token runs out, so the call doesn't first
    // fail with a 401 and go round again.
    if (authed && _expiresSoon(auth.session)) await _refresh();
    var res = await _raw(method, path, query: query, body: body, authed: authed, key: key);
    if (res.statusCode == 401 && authed && auth.session?.refreshToken != null) {
      if (await _refresh()) res = await _raw(method, path, query: query, body: body, authed: authed, key: key);
    }
    return _decode(res);
  }

  @override
  Stream<ServerEvent> events({String? lastEventId}) async* {
    if (_expiresSoon(auth.session)) await _refresh();
    Future<http.StreamedResponse> open() {
      final req = http.Request('GET', Uri.parse('$baseUrl/events'))
        ..headers.addAll({
          'Accept': 'text/event-stream',
          'Cache-Control': 'no-cache',
          'Accept-Language': '${appLang.value}-IN',
          'X-Device-Id': deviceId,
          if (lastEventId != null && lastEventId.isNotEmpty) 'Last-Event-ID': lastEventId,
          if (auth.session != null) 'Authorization': 'Bearer ${auth.session!.accessToken}',
        });
      return _http.send(req).timeout(timeout);
    }

    http.StreamedResponse res;
    try {
      res = await open();
      if (res.statusCode == 401 && auth.session?.refreshToken != null && await _refresh()) res = await open();
    } on TimeoutException {
      throw const ApiException('network', status: 0, message: 'Timed out');
    } on SocketException {
      throw const ApiException('network', status: 0, message: 'No connection');
    } on http.ClientException {
      throw const ApiException('network', status: 0, message: 'Connection failed');
    }
    if (res.statusCode != 200) {
      throw ApiException(res.statusCode == 401 ? 'not_signed_in' : 'http_${res.statusCode}', status: res.statusCode);
    }
    yield* parseServerEvents(res.stream.cast<List<int>>().transform(utf8.decoder));
  }

  static bool _expiresSoon(AuthSession? s) {
    final at = s?.expiresAt;
    return at != null && s!.refreshToken != null && at.difference(DateTime.now().toUtc()) < const Duration(seconds: 60);
  }

  static const _healthKeys = ['bloodGroup', 'allergies', 'conditions', 'heightCm', 'weightKg', 'emergencyName', 'emergencyMobile', 'notes'];

  /// The live server keeps a member's health details at
  /// `/family-members/{id}/health-profile`, not on the member. Until it moves
  /// them, save them there and read them back onto the member.
  Future<Object?> _familyHealth(String method, String path, Object? body, Object? data) async {
    final r = '${method.toUpperCase()} ${ServerCompat.route(path)}';
    Future<Map<String, dynamic>> merge(Map<String, dynamic> m) async {
      if (m['id'] == null || _healthKeys.any(m.containsKey)) return m;
      try {
        final h = await _send('GET', '/family-members/${m['id']}/health-profile');
        if (h is Map) return {...m, for (final k in _healthKeys) if (h[k] != null) k: h[k]};
      } on ApiException {
        // No consent or no profile yet: the member shows without health details.
      }
      return m;
    }

    if ((r == 'POST /family-members' || r == 'PATCH /family-members/{}') && body is Map && data is Map) {
      final health = {for (final k in _healthKeys) if (body.containsKey(k) && body[k] != null) k: body[k]};
      if (health.isEmpty || data['id'] == null) return data;
      try {
        await _send('PUT', '/family-members/${data['id']}/health-profile', body: health);
        return {...Map<String, dynamic>.from(data), ...health};
      } on ApiException {
        return data;
      }
    }
    if (r == 'GET /family-members/{}' && data is Map) return merge(Map<String, dynamic>.from(data));
    if (r == 'GET /family-members' && data is Map && data['items'] is List) {
      return {
        ...data,
        'items': [for (final e in data['items'] as List) await merge(Map<String, dynamic>.from(e as Map))],
      };
    }
    return data;
  }

  Future<http.Response> _raw(String method, String path, {Map<String, Object?>? query, Object? body, required bool authed, String? key}) async {
    final q = {
      for (final e in (query ?? const <String, Object?>{}).entries)
        if (e.value != null) e.key: '${e.value}',
    };
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: q.isEmpty ? null : q);
    final req = http.Request(method.toUpperCase(), uri)
      ..headers.addAll({
        'Accept': 'application/json',
        'Accept-Language': '${appLang.value}-IN',
        'X-Device-Id': deviceId,
        if (key != null) 'Idempotency-Key': key,
        if (authed && auth.session != null) 'Authorization': 'Bearer ${auth.session!.accessToken}',
      });
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    try {
      return await http.Response.fromStream(await _http.send(req).timeout(timeout));
    } on SocketException {
      throw const ApiException('network', status: 0, message: 'No connection');
    } on TimeoutException {
      throw const ApiException('network', status: 0, message: 'Timed out');
    } on http.ClientException {
      throw const ApiException('network', status: 0, message: 'Connection failed');
    }
  }

  Object? _decode(http.Response res) {
    final text = utf8.decode(res.bodyBytes);
    Object? json;
    if (text.isNotEmpty) {
      try {
        json = jsonDecode(text);
      } catch (_) {
        json = null;
      }
    }
    if (res.statusCode >= 400) {
      final err = json is Map ? json['error'] : null;
      // How long to wait, from the header or the error's own details.
      final retry = int.tryParse(res.headers['retry-after'] ?? '');
      if (err is Map) {
        final details = err['details'] is Map ? Map<String, Object?>.from(err['details'] as Map) : <String, Object?>{};
        if (retry != null) details.putIfAbsent('retryAfter', () => retry);
        throw ApiException('${err['code']}',
            status: res.statusCode, message: '${err['message'] ?? ''}', details: details.isEmpty ? null : details);
      }
      if (res.statusCode == 429 && retry != null) {
        throw ApiException('rate_limited', status: 429, details: {'retryAfter': retry});
      }
      throw ApiException(res.statusCode >= 500 ? 'server_error' : 'http_${res.statusCode}', status: res.statusCode);
    }
    return unwrap(json);
  }

  /// `{data: […], page, total}` → `{items: […], page, total}`; `{data: {…}}` → `{…}`.
  static Object? unwrap(Object? json) {
    if (json is Map && json.containsKey('data')) {
      final data = json['data'];
      if (data is List) return {...Map<String, dynamic>.from(json)..remove('data'), 'items': data};
      return data;
    }
    return json;
  }

  /// One refresh at a time; callers that hit 401 together share it.
  Future<bool> _refresh() => _refreshing ??= () async {
        try {
          final s = auth.session!;
          final res = await _raw('POST', '/auth/refresh', body: {'refreshToken': s.refreshToken, 'deviceId': deviceId}, authed: false);
          if (res.statusCode == 401 || res.statusCode == 403 || res.statusCode == 400) {
            // The server says this session is over (revoked, used or expired).
            await auth.expired();
            return false;
          }
          if (res.statusCode != 200) return false; // a server hiccup: keep the session, the next call retries
          final t = Map<String, dynamic>.from(unwrap(jsonDecode(res.body)) as Map);
          final access = t['accessToken'];
          if (access is! String || access.isEmpty) return false;
          final next = t['refreshToken'];
          final secs = t['accessTokenExpiresIn'];
          await auth.refreshed(s.copyWith(
            accessToken: access,
            refreshToken: next is String && next.isNotEmpty ? next : s.refreshToken,
            expiresAt: secs is int && secs > 0 ? DateTime.now().toUtc().add(Duration(seconds: secs)) : null,
          ));
          return true;
        } on ApiException {
          return false; // offline: keep the session, the next call retries
        } finally {
          _refreshing = null;
        }
      }();
}

/// The zone value [withIdempotencyKey] sets.
const kIdempotencyKeyZone = #sarvamed.idempotencyKey;

/// Runs [action] so that its POSTs send [key] as the `Idempotency-Key`
/// (the same key on every retry of one action: the server does it once).
Future<T> withIdempotencyKey<T>(String key, Future<T> Function() action) => runZoned(action, zoneValues: {kIdempotencyKeyZone: key});

/// A random v4 uuid for the `Idempotency-Key` header.
String newIdempotencyKey() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

/// Reads `text/event-stream` text into events: `event:`, `data:` (several
/// lines join with a newline), `id:`; a blank line ends one. Comments
/// (`: ping`) and `retry:` are skipped.
Stream<ServerEvent> parseServerEvents(Stream<String> text) async* {
  var event = '';
  final data = <String>[];
  String? id;
  await for (final line in text.transform(const LineSplitter())) {
    if (line.isEmpty) {
      if (data.isNotEmpty) yield ServerEvent(event.isEmpty ? 'message' : event, data.join('\n'), id: id);
      event = '';
      data.clear();
      continue;
    }
    if (line.startsWith(':')) continue;
    final i = line.indexOf(':');
    final field = i < 0 ? line : line.substring(0, i);
    var value = i < 0 ? '' : line.substring(i + 1);
    if (value.startsWith(' ')) value = value.substring(1);
    switch (field) {
      case 'event':
        event = value;
      case 'data':
        data.add(value);
      case 'id':
        id = value;
    }
  }
  if (data.isNotEmpty) yield ServerEvent(event.isEmpty ? 'message' : event, data.join('\n'), id: id);
}
