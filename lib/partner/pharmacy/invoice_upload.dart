import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;

import '../../core/api/api_client.dart';
import '../../core/data/api_exception.dart';

/// A file picked in the browser: its bytes, not a path (the website has no
/// file system).
class PickedBytes {
  const PickedBytes({required this.name, required this.mime, required this.bytes});
  final String name;
  final String mime;
  final Uint8List bytes;
}

/// Opens the computer's files for an invoice photo or PDF.
Future<PickedBytes?> pickInvoiceFile() async {
  final r = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
    withData: true,
  );
  final f = r == null || r.files.isEmpty ? null : r.files.first;
  final bytes = f?.bytes;
  if (f == null || bytes == null) return null;
  final lower = f.name.toLowerCase();
  final mime = lower.endsWith('.pdf')
      ? 'application/pdf'
      : lower.endsWith('.png')
          ? 'image/png'
          : lower.endsWith('.webp')
              ? 'image/webp'
              : 'image/jpeg';
  return PickedBytes(name: f.name, mime: mime, bytes: bytes);
}

/// Uploads like `Uploader` does (presign, then PUT), from bytes. Returns
/// the file key.
Future<String> uploadBytes(ApiClient api, PickedBytes file, {required String purpose, http.Client? client}) async {
  const maxBytes = 10 * 1024 * 1024;
  if (file.bytes.length > maxBytes) throw const ApiException('file_too_large', status: 413, message: 'Files must be under 10 MB');
  final r = Map<String, dynamic>.from(
      await api.send('POST', '/uploads/presign', body: {'purpose': purpose, 'contentType': file.mime, 'size': file.bytes.length}) as Map);
  final url = '${r['uploadUrl']}';
  if (!url.startsWith('sample://')) {
    final c = client ?? http.Client();
    try {
      final req = http.Request('${r['method'] ?? 'PUT'}', Uri.parse(url))
        ..headers.addAll({for (final e in (r['headers'] as Map? ?? const {}).entries) '${e.key}': '${e.value}'})
        ..bodyBytes = file.bytes;
      final res = await c.send(req).timeout(const Duration(minutes: 2));
      if (res.statusCode >= 300) throw ApiException('upload_failed', status: res.statusCode);
    } finally {
      if (client == null) c.close();
    }
  }
  return '${r['fileKey']}';
}
