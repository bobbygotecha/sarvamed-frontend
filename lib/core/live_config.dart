import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

/// The switches in `GET /app/config` → `features`. Each one hides every way
/// into its part of the app when it is off.
abstract final class Feature {
  static const medicineOrders = 'medicineOrders';
  static const medicineSearch = 'medicineSearch';
  static const prescriptionUpload = 'prescriptionUpload';
  static const onlinePayments = 'onlinePayments';
  static const cashOnDelivery = 'cashOnDelivery';
  static const reorder = 'reorder';
  static const refills = 'refills';
  static const invoices = 'invoices';
  static const family = 'family';
  static const records = 'records';
  static const recordsUpload = 'recordsUpload';
  static const doseReminders = 'doseReminders';
  static const medicineCabinet = 'medicineCabinet';
  static const easyMode = 'easyMode';
  static const appLock = 'appLock';
  static const notifyPush = 'notifyPush';
  static const notifySms = 'notifySms';
  static const notifyWhatsapp = 'notifyWhatsapp';
  static const wallet = 'wallet';
  static const referral = 'referral';
  static const labTests = 'labTests';
  static const doctorConsults = 'doctorConsults';
  static const videoConsults = 'videoConsults';
  static const swara = 'swara';
  static const healthInsights = 'healthInsights';
  static const medicineCompare = 'medicineCompare';
  static const abha = 'abha';
  static const supportChat = 'supportChat';

  /// On unless the server says otherwise: phase 1. Everything else stays
  /// off until the server turns it on, so nothing half-built shows by
  /// accident, and a server that forgets a phase-1 key doesn't empty the app.
  static const phaseOne = {
    medicineOrders, medicineSearch, prescriptionUpload, onlinePayments, cashOnDelivery, reorder, refills, //
    invoices, family, records, recordsUpload, doseReminders, medicineCabinet, easyMode, appLock, notifyPush, notifySms,
  };

  static const all = [
    ...phaseOne,
    notifyWhatsapp, wallet, referral, labTests, doctorConsults, videoConsults, swara, healthInsights, //
    medicineCompare, abha, supportChat,
  ];

  /// Screens that belong to a switch. Opening one while it's off does
  /// nothing but say so (a stale link or notification can still point there).
  static const screens = {
    'Search': medicineSearch,
    'Pharmacy': medicineOrders,
    'MedDetail': medicineOrders,
    'RxCart': medicineOrders,
    'RxUpload': prescriptionUpload,
    'RxCamera': prescriptionUpload,
    'RxReview': prescriptionUpload,
    'RxQuote': prescriptionUpload,
    'Refill': refills,
    'Invoice': invoices,
    'AddMember': family,
    'EditMember': family,
    'MemberProfile': family,
    'Family': family,
    'FamilyHub': family,
    'Records': records,
    'RecordSearch': records,
    'RecordViewer': records,
    'AddRecord': records,
    'DoseTracker': doseReminders,
    'MissedDose': doseReminders,
    'Cabinet': medicineCabinet,
    'Wallet': wallet,
    'WalletAdd': wallet,
    'Referral': referral,
    'LabHome': labTests,
    'LabTest': labTests,
    'LabBooked': labTests,
    'Consults': doctorConsults,
    'DocHome': doctorConsults,
    'DocList': doctorConsults,
    'DocProfile': doctorConsults,
    'DocBooked': doctorConsults,
    'DocCall': videoConsults,
    'DocSummary': doctorConsults,
    'VisitPrep': doctorConsults,
    'Analysis': healthInsights,
    'Analysing': healthInsights,
    'CompareReports': healthInsights,
    'ABHA': abha,
  };
}

/// `GET /app/config`, as last read. Kept on the phone so the app opens the
/// same way offline.
class LiveConfig {
  const LiveConfig(this.raw, {this.everything = false});

  /// Sample data shows every part of the app.
  const LiveConfig.everything() : raw = const {}, everything = true;

  final Map<String, dynamic> raw;
  final bool everything;

  Map<String, dynamic> get _features => raw['features'] is Map ? Map<String, dynamic>.from(raw['features'] as Map) : const {};

  bool on(String feature) {
    if (everything) return true;
    final v = _features[feature];
    if (v is bool) return v;
    return Feature.phaseOne.contains(feature);
  }

  /// Whether the screen called [name] may open.
  bool allows(String name) {
    final f = Feature.screens[name];
    return f == null || on(f);
  }

  Map<String, dynamic>? get _maintenance => raw['maintenance'] is Map ? Map<String, dynamic>.from(raw['maintenance'] as Map) : null;
  bool get maintenance => !everything && _maintenance?['active'] == true;
  String? get maintenanceMessage => _maintenance?['message'] as String?;

  String? _forPlatform(String key) {
    final m = raw[key];
    if (m is! Map) return null;
    final p = kIsWeb ? 'web' : (Platform.isIOS ? 'ios' : 'android');
    return m[p] as String?;
  }

  String? get minVersion => _forPlatform('minAppVersion');
  String? get latestVersion => _forPlatform('latestAppVersion');
  String? get storeUrl => _forPlatform('storeUrl');

  /// This build is older than the server accepts.
  bool mustUpdate(String current) => !everything && minVersion != null && compareVersions(current, minVersion!) < 0;

  /// A newer build is out.
  bool canUpdate(String current) => latestVersion != null && compareVersions(current, latestVersion!) < 0;

  Map<String, dynamic>? get support => raw['support'] is Map ? Map<String, dynamic>.from(raw['support'] as Map) : null;
  List<String> get languages => raw['languages'] is List ? [for (final l in raw['languages'] as List) '$l'] : const ['en', 'hi', 'gu'];
}

/// -1, 0 or 1, comparing "1.2.10" and "1.10.0" number by number.
int compareVersions(String a, String b) {
  List<int> parts(String v) => [for (final p in v.split('+').first.split('.')) int.tryParse(p) ?? 0];
  final x = parts(a), y = parts(b);
  for (var i = 0; i < 3; i++) {
    final d = (i < x.length ? x[i] : 0).compareTo(i < y.length ? y[i] : 0);
    if (d != 0) return d;
  }
  return 0;
}

/// This build's version, set from the app's info at start-up.
String appVersion = '1.0.0';

class LiveConfigNotifier extends Notifier<LiveConfig> {
  static const _key = 'app_config';
  AppLifecycleListener? _life;

  @override
  LiveConfig build() {
    if (ref.watch(sampleModeProvider)) return const LiveConfig.everything();
    LiveConfig saved = const LiveConfig({});
    final s = ref.watch(keyValueStoreProvider).getString(_key);
    if (s != null) {
      try {
        saved = LiveConfig(Map<String, dynamic>.from(jsonDecode(s) as Map));
      } catch (_) {}
    }
    // Read again whenever the app comes back to the front.
    try {
      _life = AppLifecycleListener(onResume: refresh);
      ref.onDispose(() => _life?.dispose());
    } catch (_) {}
    scheduleMicrotask(refresh);
    return saved;
  }

  Future<void> refresh() async {
    if (state.everything) return;
    try {
      final c = await ref.read(apiClientProvider).getMap('/app/config');
      state = LiveConfig(c);
      await ref.read(keyValueStoreProvider).setString(_key, jsonEncode(c));
    } catch (_) {
      // Keep the last one we had.
    }
  }
}

final liveConfigProvider = NotifierProvider<LiveConfigNotifier, LiveConfig>(LiveConfigNotifier.new);

/// Whether [feature] is live (rebuilds when the config changes).
bool featureOn(WidgetRef ref, String feature) => ref.watch(liveConfigProvider).on(feature);

/// The config, read once outside a build (taps, navigation).
LiveConfig liveConfigOf(BuildContext context) => ProviderScope.containerOf(context, listen: false).read(liveConfigProvider);
