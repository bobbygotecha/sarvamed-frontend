import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/providers.dart';
import '../../features/auth/auth_controller.dart';

/// A live update from the server: `record.analysed`, `order.updated`...
class AppEvent {
  const AppEvent(this.type, this.data);
  final String type;
  final Map<String, dynamic> data;

  String? str(String k) {
    final v = data[k];
    return v == null || '$v'.isEmpty ? null : '$v';
  }

  /// From a server-sent event: named by `event:`, or by the `type` in its
  /// data. The data may come wrapped in `{data: {...}}`.
  static AppEvent? fromServer(ServerEvent e) {
    Object? json;
    try {
      json = e.data.isEmpty ? null : jsonDecode(e.data);
    } catch (_) {
      json = null;
    }
    var data = json is Map ? Map<String, dynamic>.from(json) : <String, dynamic>{};
    final type = e.event == 'message' ? '${data['type'] ?? data['event'] ?? ''}' : e.event;
    if (data['data'] is Map && !data.containsKey('recordId') && !data.containsKey('id')) {
      data = Map<String, dynamic>.from(data['data'] as Map);
    }
    return type.isEmpty ? null : AppEvent(type, data);
  }
}

/// Every live update the app hears while it's open. The connection below
/// feeds it; tests add to it directly.
final appEventBus = StreamController<AppEvent>.broadcast();

/// The `record.analysed` event: a lab report has been read.
const recordAnalysed = 'record.analysed';

/// Lab reports the person was told "we'll let you know" about: when one
/// is read while the app is open, a banner says so.
final Set<String> awaitedReports = {};

/// True while the Reading screen itself is waiting for a report and will
/// open it; the banner stays away then.
bool readingScreenWaiting = false;

/// Keeps the app's `/events` connection open while someone is signed in to
/// the live server and the app is in front, reconnecting after a drop.
/// Each event goes to [appEventBus].
class AppEventsConnection with WidgetsBindingObserver {
  AppEventsConnection(this.ref);
  final WidgetRef ref;

  StreamSubscription<ServerEvent>? _sub;
  Timer? _retry;
  String? _lastId;
  int _fails = 0;
  bool _started = false;
  bool _front = true;

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _connect();
  }

  void stop() {
    _started = false;
    WidgetsBinding.instance.removeObserver(this);
    _close();
  }

  /// Signed in or out: connect or let go.
  void refresh() {
    if (!_started) return;
    if (_wanted) {
      if (_sub == null && _retry == null) _connect();
    } else {
      _close();
    }
  }

  bool get _wanted => _front && !ref.read(sampleModeProvider) && ref.read(authStateProvider).signedIn;

  void _close() {
    _retry?.cancel();
    _retry = null;
    _sub?.cancel();
    _sub = null;
  }

  void _connect() {
    _close();
    if (!_wanted) return;
    final stream = ref.read(apiClientProvider).events(lastEventId: _lastId);
    _sub = stream.listen(
      (e) {
        _fails = 0;
        if (e.id != null) _lastId = e.id;
        final ev = AppEvent.fromServer(e);
        if (ev != null) appEventBus.add(ev);
      },
      onError: (_) => _again(),
      onDone: _again,
      cancelOnError: true,
    );
  }

  void _again() {
    _sub = null;
    if (!_started || !_wanted) return;
    _fails++;
    // 2 s, 4 s, 8 s... up to a minute.
    final wait = Duration(seconds: (1 << _fails.clamp(1, 6)).clamp(2, 60));
    _retry = Timer(wait, () {
      _retry = null;
      _connect();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final front = state == AppLifecycleState.resumed;
    if (front == _front) return;
    _front = front;
    if (front) {
      _fails = 0;
      _connect();
    } else {
      _close();
    }
  }
}

/// The link a `record.analysed` event leads to: its analysis when the
/// report was read, otherwise the record itself.
String recordAnalysedLink(String recordId, String? status) =>
    status == 'done' ? 'sarvamed://records/$recordId/analysis' : 'sarvamed://records/$recordId';
