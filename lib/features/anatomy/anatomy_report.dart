import 'package:flutter/foundation.dart';

/// One measured value, as the API's ResultValue.
class Finding {
  const Finding(this.name, this.value, this.unit, this.low, this.high, this.flag, {this.refText, this.kind});

  final String name;
  final String value;
  final String unit;
  final num? low;
  final num? high;

  /// normal | high | low | abnormal | unknown (critical in older data)
  final String flag;

  /// The lab's own range as printed ("Negative", "< 200"), when it isn't two numbers.
  final String? refText;

  /// The test's code on the server (ldl, hba1c ...), when it has one.
  final String? kind;

  /// Outside the lab's range.
  bool get off => const {'high', 'low', 'abnormal', 'critical'}.contains(flag);

  String get range {
    if (low != null && high != null) return '$low–$high $unit';
    if (high != null) return 'under $high $unit';
    if (low != null) return 'over $low $unit';
    return refText ?? '';
  }

  /// Reads the API's result (`name`, `value`, `value2`, `valueText` ...) and
  /// the older shape (`testName`).
  static Finding fromJson(Map<String, dynamic> j) {
    String num2(Object? v) => v is num ? (v % 1 == 0 ? '${v.toInt()}' : '$v') : '${v ?? ''}';
    final text = j['valueText'];
    final v = j['value'];
    final v2 = j['value2'];
    final value = v == null && text is String && text.isNotEmpty ? text : (v2 == null ? num2(v) : '${num2(v)}/${num2(v2)}');
    final rt = j['refText'];
    return Finding(
      '${j['name'] ?? j['testName'] ?? ''}',
      value,
      '${j['unit'] ?? ''}',
      _num(j['refLow']),
      _num(j['refHigh']),
      '${j['flag'] ?? 'unknown'}',
      refText: rt is String && rt.isNotEmpty ? rt : null,
      kind: j['kind'] is String ? j['kind'] as String : null,
    );
  }

  static num? _num(Object? v) => v is num ? v : num.tryParse('${v ?? ''}');
}

/// A body system's key, from the API (`key`) or the older shape (`system`).
String systemKey(Map<String, dynamic> s) => '${s['key'] ?? s['system'] ?? 'other'}';

/// Its plain-language line (`summary`; `headline` in the older shape).
String? systemSummary(Map<String, dynamic> s) {
  final v = s['summary'] ?? s['headline'];
  return v is String && v.isNotEmpty ? v : null;
}

/// normal | watch | alert | unknown, whichever words the server used.
String systemStatus(Map<String, dynamic> s) => switch ('${s['status'] ?? ''}') {
      'normal' || 'good' => 'normal',
      'watch' || 'attention' => 'watch',
      'alert' || 'critical' => 'alert',
      _ => 'unknown',
    };

/// What the 3D body shows for one body system.
class OrganReport {
  const OrganReport({
    required this.key,
    required this.label,
    this.value,
    this.tone = 'none',
    this.headline,
    this.findings = const [],
    this.anchor,
    this.systemic = false,
    this.system = '',
  });

  /// Structure in the model (heart, liver, kidney_r ...) or `systemic:<system>`.
  final String key;
  final String label;
  final String? value;

  /// ok | warn | bad | none
  final String tone;
  final String? headline;
  final List<Finding> findings;
  final List<double>? anchor;
  final bool systemic;

  /// API body system this entry stands for (heart, diabetes, kidney ...).
  final String system;

  Map<String, Object?> toJson() => {
        'key': key,
        'label': label,
        'value': value,
        'tone': tone,
        if (anchor != null) 'anchor': anchor,
      };
}

/// The design's own sample (Papa's report) until a member's results are loaded.
const kSampleReport = <OrganReport>[
  OrganReport(key: 'heart', label: 'Heart', value: 'LDL 132 mg/dL', tone: 'warn'),
  OrganReport(key: 'pancreas', label: 'Pancreas', value: 'HbA1c 7.4 %', tone: 'warn'),
  OrganReport(key: 'kidney_r', label: 'Kidneys', value: 'eGFR 88', tone: 'ok'),
  OrganReport(key: 'liver', label: 'Liver'),
  OrganReport(key: 'lung_l', label: 'Lungs'),
];

/// True when the member shown is female (different body model).
final ValueNotifier<bool> anatomyFemale = ValueNotifier(false);

/// The report the Analysis screen shows. Set when a member's insights load.
final ValueNotifier<List<OrganReport>> anatomyReport = ValueNotifier(kSampleReport);

// body system (API enum) -> structure in the model and its label
const _organFor = <String, (String, String)>{
  'heart': ('heart', 'Heart'),
  'diabetes': ('pancreas', 'Pancreas'),
  'kidney': ('kidney_r', 'Kidneys'),
  'liver': ('liver', 'Liver'),
  'lungs': ('lung_l', 'Lungs'),
  'thyroid': ('larynx', 'Thyroid'),
  'bones': ('femur_l', 'Bones'),
};
const _systemicLabel = <String, String>{
  'blood': 'Blood',
  'vitamins': 'Vitamins',
  'electrolytes': 'Electrolytes',
  'inflammation': 'Inflammation',
  'urine': 'Urine',
  'vitals': 'Vitals',
  'other': 'Other',
};
const _thyroidAnchor = [0.0, 1.47, 0.055];

String _short(String n) {
  const abbr = {'LDL cholesterol': 'LDL', 'HDL cholesterol': 'HDL', 'Haemoglobin': 'Hb', 'Creatinine': 'Creat.'};
  return abbr[n] ?? n;
}

int _rank(String flag) => switch (flag) { 'critical' => 3, 'high' || 'low' || 'abnormal' => 2, 'normal' => 1, _ => 0 };

/// Turns `GET /family-members/{id}/insights` into dots on the body.
List<OrganReport> reportFromInsights(Map<String, dynamic> insights) {
  final out = <OrganReport>[];
  final seen = <String>{};
  for (final raw in (insights['bodySystems'] as List? ?? const [])) {
    final s = Map<String, dynamic>.from(raw as Map);
    final system = systemKey(s);
    final findings = [for (final f in (s['findings'] as List? ?? const [])) Finding.fromJson(Map<String, dynamic>.from(f as Map))];
    final worst = findings.isEmpty ? null : findings.reduce((a, b) => _rank(b.flag) > _rank(a.flag) ? b : a);
    final tone = worst == null
        ? 'none'
        : (systemStatus(s) == 'alert' || worst.flag == 'critical'
            ? 'bad'
            : switch (worst.flag) { 'high' || 'low' || 'abnormal' => 'warn', 'normal' => 'ok', _ => 'none' });
    final value = worst == null ? null : '${_short(worst.name)} ${worst.value}${worst.unit.isEmpty ? '' : ' ${worst.unit}'}';
    final organ = _organFor[system];
    if (organ != null) {
      seen.add(system);
      out.add(OrganReport(
        key: organ.$1,
        label: organ.$2,
        value: value,
        tone: tone,
        headline: systemSummary(s),
        findings: findings,
        anchor: system == 'thyroid' ? _thyroidAnchor : null,
        system: system,
      ));
    } else {
      // No place on the body: shown as a pill and a card of its own.
      final label = s['label'];
      out.add(OrganReport(
        key: 'systemic:$system',
        label: _systemicLabel[system] ?? (label is String && label.isNotEmpty ? label : system),
        value: value,
        tone: tone,
        headline: systemSummary(s),
        findings: findings,
        systemic: true,
        system: system,
      ));
    }
  }
  // organs people expect to see even when untested
  for (final e in const [('liver', 'liver', 'Liver'), ('lungs', 'lung_l', 'Lungs')]) {
    if (!seen.contains(e.$1)) out.add(OrganReport(key: e.$2, label: e.$3, system: e.$1));
  }
  return out;
}

/// Which report entry a tapped structure belongs to (kidney_l -> kidney_r ...).
OrganReport? reportFor(List<OrganReport> report, String key) {
  const group = {'kidney_l': 'kidney_r', 'lung_r': 'lung_l', 'coronary_arteries': 'heart', 'gallbladder': 'liver'};
  final k = group[key] ?? key;
  for (final r in report) {
    if (r.key == k) return r;
  }
  return null;
}
