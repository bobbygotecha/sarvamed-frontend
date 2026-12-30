import '../data/api_exception.dart';

/// Talks to the SarvaMed API. The app only ever sees this interface, so the
/// in-memory [FakeApi] and the real HTTP client are interchangeable.
abstract class ApiClient {
  /// [path] is the contract path, e.g. `/orders/SM-482913`. Returns decoded
  /// JSON (a map or a list) or null for 204.
  Future<Object?> send(
    String method,
    String path, {
    Map<String, Object?>? query,
    Object? body,
  });

  Future<Map<String, dynamic>> getMap(String path, {Map<String, Object?>? query}) async =>
      Map<String, dynamic>.from(await send('GET', path, query: query) as Map);

  Future<List<dynamic>> getList(String path, {Map<String, Object?>? query}) async =>
      List<dynamic>.from(await send('GET', path, query: query) as List);

  /// The rows of a list endpoint, whether it answers with a bare list or
  /// with `{ items: [...] }` (paged lists, and the real API's envelope).
  Future<List<Map<String, dynamic>>> getItems(String path, {Map<String, Object?>? query}) async {
    final r = await send('GET', path, query: query);
    final list = r is List ? r : (r is Map ? (r['items'] as List? ?? const []) : const []);
    return [for (final e in list) Map<String, dynamic>.from(e as Map)];
  }

  /// The server's live updates while the app is open (`GET /events`,
  /// server-sent events). Ends when the connection does; the caller
  /// reconnects with the last event's id. Empty unless the client has a
  /// live server (the sample and tests never stream).
  Stream<ServerEvent> events({String? lastEventId}) => const Stream<ServerEvent>.empty();
}

/// One server-sent event: its name (`event:`), its `data:` text and `id:`.
class ServerEvent {
  const ServerEvent(this.event, this.data, {this.id});
  final String event;
  final String data;
  final String? id;
}

/// Thrown by [FakeApi] in the same shape as the contract's error body.
ApiException fakeError(int status, String code, String message) => ApiException(code, status: status, message: message);
