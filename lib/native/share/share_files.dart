import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/reporting.dart';

/// A file to attach when sharing.
class ShareFile {
  const ShareFile(this.name, this.bytes, {this.mime = 'application/pdf'});
  final String name;
  final Uint8List bytes;
  final String mime;
}

/// Opens the share sheet with [text] and the [files] attached. Files are
/// written to a private temporary folder first and replaced on every share.
Future<void> shareWithFiles(BuildContext context, {required String text, String? subject, List<ShareFile> files = const []}) async {
  HapticFeedback.selectionClick();
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null || !box.hasSize ? null : box.localToGlobal(Offset.zero) & box.size;
  try {
    final dir = Directory('${Directory.systemTemp.path}/sarvamed_share');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    final xfiles = <XFile>[];
    for (final f in files) {
      final path = '${dir.path}/${f.name}';
      await File(path).writeAsBytes(f.bytes, flush: true);
      xfiles.add(XFile(path, mimeType: f.mime, name: f.name));
    }
    await SharePlus.instance.share(ShareParams(
      text: text,
      subject: subject,
      files: xfiles.isEmpty ? null : xfiles,
      sharePositionOrigin: origin,
    ));
  } catch (e, s) {
    reportError(e, s, 'share');
  }
}

/// A safe file name: "Rajesh Sharma – HbA1c report.pdf" → "Rajesh-Sharma-HbA1c-report.pdf".
String fileName(String s) => '${s.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '')}.pdf';
