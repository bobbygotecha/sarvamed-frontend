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

  /// False under `flutter test`, where there is no platform WebView.
  static bool get supported => !kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST');

  @override
  State<AnatomyView> createState() => _AnatomyViewState();
}

class _AnatomyViewState extends State<AnatomyView> {
  WebViewController? _c;
  bool _ready = false;
  late List<OrganReport> _report;

  @override
  void initState() {
    super.initState();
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
