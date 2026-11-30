import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;

/// Serves the bundled 3D anatomy viewer (assets/anatomy) over loopback HTTP.
///
/// The viewer is an ES-module page that fetches a 7 MB model, which browsers
/// refuse to do from file:// URLs, so a tiny in-process server hands the
/// assets to the WebView instead. Only 127.0.0.1 is bound.
class AnatomyServer {
  AnatomyServer._();
  static final AnatomyServer instance = AnatomyServer._();

  HttpServer? _server;
  Future<String>? _starting;

  /// Base URL such as http://127.0.0.1:51234 (started on first use).
  Future<String> baseUrl() => _starting ??= _start();

  Future<String> _start() async {
    final s = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server = s;
    s.listen(_handle);
    return 'http://127.0.0.1:${s.port}';
  }

  Future<void> close() async {
    await _server?.close(force: true);
    _server = null;
    _starting = null;
  }

  static const _types = <String, String>{
    'html': 'text/html; charset=utf-8',
    'js': 'text/javascript; charset=utf-8',
    'mjs': 'text/javascript; charset=utf-8',
    'json': 'application/json',
    'glb': 'model/gltf-binary',
    'ttf': 'font/ttf',
    'woff2': 'font/woff2',
    'png': 'image/png',
    'md': 'text/plain; charset=utf-8',
  };

  Future<void> _handle(HttpRequest req) async {
    try {
      var path = Uri.decodeComponent(req.uri.path);
      if (path == '/') path = '/index.html';
      if (path.contains('..')) {
        req.response.statusCode = HttpStatus.forbidden;
        await req.response.close();
        return;
      }
      final data = await rootBundle.load('assets/anatomy$path');
      final ext = path.contains('.') ? path.substring(path.lastIndexOf('.') + 1) : '';
      req.response.headers
        ..contentType = ContentType.parse(_types[ext] ?? 'application/octet-stream')
        ..set('Cache-Control', 'public, max-age=86400')
        ..set('Access-Control-Allow-Origin', '*');
      req.response.contentLength = data.lengthInBytes;
      if (req.method != 'HEAD') {
        req.response.add(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      }
    } catch (_) {
      req.response.statusCode = HttpStatus.notFound;
    }
    await req.response.close();
  }
}
