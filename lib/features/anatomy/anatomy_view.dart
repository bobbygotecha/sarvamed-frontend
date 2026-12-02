import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../native/kit/tokens.dart';
import 'anatomy_report.dart';
import 'anatomy_server.dart';
import 'organ_sheet.dart';

/// Interactive 3D anatomy (three.js viewer in a WebView).
///
/// Drag to rotate, pinch to zoom, tap an organ to fly to it. The app drives it
/// with [report] (dots, labels and colours) and hears back through [onOrgan].
class AnatomyView extends StatefulWidget {
  const AnatomyView({super.key, this.report, this.onOrgan, this.female = false, this.showSheet = true});

  /// Open the native details sheet when an organ is tapped.
  final bool showSheet;

  /// Which body model to load.
  final bool female;

  /// Defaults to [anatomyReport], which the Analysis screen fills from the API.
  final List<OrganReport>? report;
  final ValueChanged<String?>? onOrgan;

  /// A still picture (JPEG) of the anatomy on screen, with its labels, or
  /// null when no anatomy is showing.
  static Future<Uint8List?> snapshot() async {
    final s = _AnatomyViewState._live;
    if (s == null || !s._ready || s._c == null) return null;
    final done = Completer<Uint8List?>();
    s._shot = done;
    await s._c!.runJavaScript('window.smApi && smApi.snapshot && smApi.snapshot()');
    return done.future.timeout(const Duration(seconds: 4), onTimeout: () => null);
  }

  /// Close-up pictures (JPEG) of the given organs, keyed by organ. Empty when
  /// no anatomy is showing.
  static Future<Map<String, Uint8List>> organSnapshots(List<String> keys) async {
    final s = _AnatomyViewState._live;
    if (s == null || !s._ready || s._c == null || keys.isEmpty) return const {};
    final done = Completer<Map<String, Uint8List>>();
    s._organs = done;
    await s._c!.runJavaScript('window.smApi && smApi.organShots && smApi.organShots(${jsonEncode(keys)})');
    return done.future.timeout(const Duration(seconds: 6), onTimeout: () => const {});
  }

  /// False under `flutter test`, where there is no platform WebView.
  static bool get supported => !kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST');

  @override
  State<AnatomyView> createState() => _AnatomyViewState();
}

class _AnatomyViewState extends State<AnatomyView> {
  static _AnatomyViewState? _live;
  Completer<Uint8List?>? _shot;
  Completer<Map<String, Uint8List>>? _organs;
  WebViewController? _c;
  bool _ready = false;
  late List<OrganReport> _report;

  @override
  void initState() {
    super.initState();
    _live = this;
    _report = widget.report ?? anatomyReport.value;
    anatomyReport.addListener(_onReport);
    if (AnatomyView.supported) _init();
  }

  void _onReport() {
    if (widget.report != null) return;
    _report = anatomyReport.value;
    _push();
  }

  @override
  void dispose() {
    anatomyReport.removeListener(_onReport);
    if (identical(_live, this)) _live = null;
    super.dispose();
  }

  Future<void> _init() async {
    final base = await AnatomyServer.instance.baseUrl();
    final c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(kBlack00)
      ..addJavaScriptChannel('Sm', onMessageReceived: _onMessage)
      ..loadRequest(Uri.parse('$base/index.html${widget.female ? '?sex=f' : ''}'));
    if (!mounted) return;
    setState(() => _c = c);
  }

  void _onMessage(JavaScriptMessage m) {
    final Object? d;
    try {
      d = jsonDecode(m.message);
    } catch (_) {
      return;
    }
    if (d is! Map) return;
    switch (d['type']) {
      case 'ready':
        _ready = true;
        _push();
        break;
      case 'snapshot':
        final data = d['data'];
        final shot = _shot;
        _shot = null;
        if (shot == null || shot.isCompleted) break;
        if (data is String && data.contains(',')) {
          try {
            shot.complete(base64Decode(data.substring(data.indexOf(',') + 1)));
          } catch (_) {
            shot.complete(null);
          }
        } else {
          shot.complete(null);
        }
        break;
      case 'organs':
        final done = _organs;
        _organs = null;
        if (done == null || done.isCompleted) break;
        final out = <String, Uint8List>{};
        final data = d['data'];
        if (data is Map) {
          data.forEach((k, v) {
            if (v is String && v.contains(',')) {
              try {
                out['$k'] = base64Decode(v.substring(v.indexOf(',') + 1));
              } catch (_) {}
            }
          });
        }
        done.complete(out);
        break;
      case 'organ':
        final key = d['key'] as String?;
        widget.onOrgan?.call(key);
        if (key != null && mounted && widget.showSheet) {
          final r = reportFor(_report, key);
          if (r != null && r.findings.isNotEmpty) showOrganSheet(context, r);
        }
        break;
    }
  }

  void _push() {
    if (!_ready) return;
    final json = jsonEncode([for (final r in _report) r.toJson()]);
    _c?.runJavaScript('window.smApi && smApi.setReport($json)');
  }

  @override
  void didUpdateWidget(AnatomyView old) {
    super.didUpdateWidget(old);
    if (widget.report != null && !identical(old.report, widget.report)) {
      _report = widget.report!;
      _push();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) return const SizedBox.expand();
    return WebViewWidget(
      controller: c,
      gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new)},
    );
  }
}
