import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/device/upload.dart';
import '../../core/providers.dart';
import 'rx_draft.dart';

/// A medicine in the catalogue that a prescribed line was matched to.
class RxMatch {
  const RxMatch({required this.medicineId, required this.name, this.strength = '', this.price, this.mrp, this.rxRequired = false});
  final int medicineId;
  final String name;
  final String strength;
  final double? price;
  final double? mrp;
  final bool rxRequired;

  static RxMatch? fromJson(Object? v) {
    if (v is! Map) return null;
    final id = v['medicineId'];
    if (id is! num) return null;
    double? d(Object? x) => x is num ? x.toDouble() : (x is String ? double.tryParse(x) : null);
    return RxMatch(
      medicineId: id.toInt(),
      name: '${v['name'] ?? ''}',
      strength: '${v['strength'] ?? ''}',
      price: d(v['price']),
      mrp: d(v['mrp']),
      rxRequired: v['rxRequired'] == true,
    );
  }
}

/// One line the doctor wrote, as read from the prescription.
class RxMed {
  const RxMed({required this.name, this.strength = '', this.dosage = '', this.frequency = '', this.duration = '', this.quantity, this.match});
  final String name;
  final String strength;
  final String dosage;
  final String frequency;
  final String duration;
  final int? quantity;
  final RxMatch? match;

  /// "Telmisartan 40 mg".
  String get label => [name, if (strength.isNotEmpty && !name.contains(strength)) strength].join(' ');

  /// "1 tab · twice a day · 30 days", what is known of it.
  String get how => [dosage, frequency, duration].where((e) => e.isNotEmpty).join(' · ');

  factory RxMed.fromJson(Map<String, dynamic> j) {
    String s(Object? v) => v == null ? '' : '$v'.trim();
    final q = j['quantity'];
    return RxMed(
      name: s(j['name']),
      strength: s(j['strength']),
      dosage: s(j['dosage']),
      frequency: s(j['frequency']),
      duration: s(j['duration']),
      quantity: q is num ? q.toInt() : int.tryParse(s(q).replaceAll(RegExp(r'[^0-9]'), '')),
      match: RxMatch.fromJson(j['match']),
    );
  }
}

/// What the server read from the prescription (`POST /prescriptions/read`).
///
/// [status] is `done`, `unclear`, `not_prescription` or `failed`. Anything
/// that goes wrong (the route missing on an older server, a timeout, an
/// error) counts as `failed`: the app then claims nothing, and the
/// pharmacist reads the prescription as before.
class RxRead {
  const RxRead({required this.status, this.readId, this.doctorName = '', this.date, this.patientName = '', this.medicines = const []});
  const RxRead.failed() : this(status: 'failed');

  final String status;
  final String? readId;
  final String doctorName;
  final DateTime? date;
  final String patientName;
  final List<RxMed> medicines;

  bool get done => status == 'done' && medicines.isNotEmpty;
  List<RxMed> get matched => [for (final m in medicines) if (m.match != null) m];
  List<RxMed> get unmatched => [for (final m in medicines) if (m.match == null) m];

  factory RxRead.fromJson(Map<String, dynamic> j) {
    const known = {'done', 'unclear', 'not_prescription', 'failed'};
    var status = '${j['status'] ?? ''}';
    if (!known.contains(status)) status = j['isPrescription'] == false ? 'not_prescription' : 'failed';
    final name = '${j['doctorName'] ?? ''}'.trim();
    final id = j['readId'];
    return RxRead(
      status: status,
      readId: id is String && id.isNotEmpty ? id : null,
      doctorName: name,
      date: readDate(j['date']),
      patientName: '${j['patientName'] ?? ''}'.trim(),
      medicines: [
        for (final m in (j['medicines'] as List? ?? const []))
          if (m is Map && '${m['name'] ?? ''}'.trim().isNotEmpty) RxMed.fromJson(Map<String, dynamic>.from(m))
      ],
    );
  }
}

/// A date as read off a page: ISO, or day/month/year as Indian
/// prescriptions write it ("12/08/2026", "12-08-26").
DateTime? readDate(Object? v) {
  final t = '${v ?? ''}'.trim();
  if (t.isEmpty) return null;
  final iso = DateTime.tryParse(t);
  if (iso != null) return iso;
  final m = RegExp(r'^(\d{1,2})[/.-](\d{1,2})[/.-](\d{2}|\d{4})$').firstMatch(t);
  if (m == null) return null;
  final d = int.parse(m[1]!), mo = int.parse(m[2]!);
  var y = int.parse(m[3]!);
  if (y < 100) y += 2000;
  if (mo < 1 || mo > 12 || d < 1 || d > 31) return null;
  return DateTime(y, mo, d);
}

/// The picked pages, uploaded once, and what was read from them.
class RxScan {
  const RxScan({this.keys, this.read, this.reading = false});
  static const none = RxScan();

  /// The uploaded file keys (null until uploaded, or if the upload failed;
  /// the order then uploads the pages itself).
  final List<String>? keys;
  final RxRead? read;
  final bool reading;
}

/// Starts over whenever the pages change.
class RxScanner extends Notifier<RxScan> {
  static const timeout = Duration(seconds: 25);

  @override
  RxScan build() {
    ref.watch(rxDraftProvider);
    return RxScan.none;
  }

  /// Uploads the pages and asks the server to read them. Never throws.
  Future<void> start() async {
    if (state.reading || state.read != null) return;
    final pages = ref.read(rxDraftProvider);
    final sample = ref.read(appConfigProvider).useSampleData;
    if (pages.isEmpty && !sample) return;
    state = const RxScan(reading: true);
    final api = ref.read(apiClientProvider);
    List<String>? keys;
    RxRead read;
    try {
      // With sample data and nothing picked (the demo path) a sample page stands in.
      keys = pages.isEmpty ? const ['prescription/sample.jpg'] : await Uploader(api).upload(pages);
      final r = await api.send('POST', '/prescriptions/read', body: {'fileKeys': keys}).timeout(timeout);
      read = r is Map ? RxRead.fromJson(Map<String, dynamic>.from(r)) : const RxRead.failed();
    } catch (_) {
      read = const RxRead.failed();
    }
    // The pages may have changed meanwhile: that started a new scan.
    if (!identical(pages, ref.read(rxDraftProvider))) return;
    state = RxScan(keys: keys, read: read);
  }
}

final rxScanProvider = NotifierProvider<RxScanner, RxScan>(RxScanner.new);
