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
}

/// Thrown by [FakeApi] in the same shape as the contract's error body.
ApiException fakeError(int status, String code, String message) =>
    ApiException(code, status: status, message: message);
