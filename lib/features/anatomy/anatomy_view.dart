import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'anatomy_server.dart';

/// One organ's line on the 3D body: which structure, what to say, how it went.
class OrganReport {
  const OrganReport(this.key, this.label, this.value, this.tone);

  /// Structure name in the model (heart, liver, kidney_r, lung_l, pancreas ...).
  final String key;
  final String label;
  final String? value;

  /// warn | ok | none
  final String tone;

  Map<String, Object?> toJson() => {'key': key, 'label': label, 'value': value, 'tone': tone};
}

/// The design's sample report (used until a member's real results are bound).
const kSampleReport = <OrganReport>[
  OrganReport('heart', 'Heart', 'LDL 132 mg/dL', 'warn'),
  OrganReport('pancreas', 'Pancreas', 'HbA1c 7.4 %', 'warn'),
  OrganReport('kidney_r', 'Kidneys', 'eGFR 88', 'ok'),
  OrganReport('liver', 'Liver', null, 'none'),
  OrganReport('lung_l', 'Lungs', null, 'none'),
];

/// Interactive 3D anatomy (three.js viewer in a WebView).
///
/// Drag to rotate, pinch to zoom, tap an organ to fly to it. The app drives it
/// with [report] (dots, labels and colours) and hears back through [onOrgan].
class AnatomyView extends StatefulWidget {
  const AnatomyView({super.key, this.report = kSampleReport, this.onOrgan});

  final List<OrganReport> report;
  final ValueChanged<String?>? onOrgan;

  /// False under `flutter test`, where there is no platform WebView.
  static bool get supported => !kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST');

  @override
  State<AnatomyView> createState() => _AnatomyViewState();
}

class _AnatomyViewState extends State<AnatomyView> {
  WebViewController? _c;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    if (AnatomyView.supported) _init();
  }

  Future<void> _init() async {
    final base = await AnatomyServer.instance.baseUrl();
    final c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..addJavaScriptChannel('Sm', onMessageReceived: _onMessage)
      ..loadRequest(Uri.parse('$base/index.html'));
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
        widget.onOrgan?.call(d['key'] as String?);
        break;
    }
  }

  void _push() {
    if (!_ready) return;
    final json = jsonEncode([for (final r in widget.report) r.toJson()]);
    _c?.runJavaScript('window.smApi && smApi.setReport($json)');
  }

  @override
  void didUpdateWidget(AnatomyView old) {
    super.didUpdateWidget(old);
    if (!listEquals(old.report.map((r) => r.toJson().toString()).toList(),
        widget.report.map((r) => r.toJson().toString()).toList())) {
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
