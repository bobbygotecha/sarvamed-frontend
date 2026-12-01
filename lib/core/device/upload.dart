import 'dart:io';

import 'package:http/http.dart' as http;

import '../api/api_client.dart';
import '../data/api_exception.dart';
import 'media.dart';

/// Uploads files the way the API asks: get a presigned URL from
/// `/uploads/presign`, PUT the bytes there, and keep the returned file key.
class Uploader {
  Uploader(this._api, {http.Client? client}) : _http = client ?? http.Client();
  final ApiClient _api;
  final http.Client _http;

  static const maxBytes = 10 * 1024 * 1024;

  Future<List<String>> upload(List<PickedPage> pages, {String purpose = 'prescription'}) async {
    final keys = <String>[];
    for (final p in pages) {
      if (p.size > maxBytes) throw const ApiException('file_too_large', status: 413, message: 'Files must be under 10 MB');
      final r = Map<String, dynamic>.from(
          await _api.send('POST', '/uploads/presign', body: {'purpose': purpose, 'contentType': p.mime, 'size': p.size}) as Map);
      final url = '${r['uploadUrl']}';
      if (!url.startsWith('sample://')) {
        final headers = {for (final e in (r['headers'] as Map? ?? const {}).entries) '${e.key}': '${e.value}'};
        final req = http.Request('${r['method'] ?? 'PUT'}', Uri.parse(url))
          ..headers.addAll(headers)
          ..bodyBytes = await File(p.path).readAsBytes();
        final res = await _http.send(req).timeout(const Duration(minutes: 2));
        if (res.statusCode >= 300) throw ApiException('upload_failed', status: res.statusCode);
      }
      keys.add('${r['fileKey']}');
    }
    return keys;
  }
}
