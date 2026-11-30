import 'package:flutter/foundation.dart';

/// One measured value, as the API's ResultValue.
class Finding {
  const Finding(this.name, this.value, this.unit, this.low, this.high, this.flag);

  final String name;
  final String value;
  final String unit;
  final num? low;
  final num? high;

  /// low | normal | high | critical
  final String flag;

  String get range {
    if (low != null && high != null) return '$low–$high $unit';
    if (high != null) return 'under $high $unit';
    if (low != null) return 'over $low $unit';
    return '';
  }

  static Finding fromJson(Map<String, dynamic> j) => Finding(
        '${j['testName']}',
        '${j['value']}',
        '${j['unit'] ?? ''}',
        j['refLow'] as num?,
        j['refHigh'] as num?,
        '${j['flag'] ?? 'normal'}',
      );
}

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
final ValueNotifier<bool> dcAnatomyFemale = ValueNotifier(false);

/// The report the Analysis screen shows. Set when a member's insights load.
final ValueNotifier<List<OrganReport>> dcAnatomyReport = ValueNotifier(kSampleReport);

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
const _systemicLabel = <String, String>{'blood': 'Blood', 'vitamins': 'Vitamins', 'other': 'Other'};
const _thyroidAnchor = [0.0, 1.47, 0.055];

String _short(String n) {
  const abbr = {'LDL cholesterol': 'LDL', 'HDL cholesterol': 'HDL', 'Haemoglobin': 'Hb', 'Creatinine': 'Creat.'};
  return abbr[n] ?? n;
}

int _rank(String flag) => switch (flag) { 'critical' => 3, 'high' || 'low' => 2, _ => 1 };

/// Turns `GET /family-members/{id}/insights` into dots on the body.
List<OrganReport> reportFromInsights(Map<String, dynamic> insights) {
  final out = <OrganReport>[];
  final seen = <String>{};
  for (final raw in (insights['bodySystems'] as List? ?? const [])) {
    final s = Map<String, dynamic>.from(raw as Map);
    final system = '${s['system']}';
    final findings = [for (final f in (s['findings'] as List? ?? const [])) Finding.fromJson(Map<String, dynamic>.from(f as Map))];
    final worst = findings.isEmpty ? null : findings.reduce((a, b) => _rank(b.flag) > _rank(a.flag) ? b : a);
    final tone = worst == null ? 'none' : switch (worst.flag) { 'critical' => 'bad', 'high' || 'low' => 'warn', _ => 'ok' };
    final value = worst == null ? null : '${_short(worst.name)} ${worst.value}${worst.unit.isEmpty ? '' : ' ${worst.unit}'}';
    final organ = _organFor[system];
    if (organ != null) {
      seen.add(system);
      out.add(OrganReport(
        key: organ.$1,
        label: organ.$2,
        value: value,
        tone: tone,
        headline: s['headline'] as String?,
        findings: findings,
        anchor: system == 'thyroid' ? _thyroidAnchor : null,
        system: system,
      ));
    } else if (_systemicLabel.containsKey(system)) {
      out.add(OrganReport(
        key: 'systemic:$system',
        label: _systemicLabel[system]!,
        value: value,
        tone: tone,
        headline: s['headline'] as String?,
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
