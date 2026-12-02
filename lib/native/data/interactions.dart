/// A small, conservative check for well-known medicine clashes.
///
/// It only knows common pairs prescribed in India and never replaces a
/// pharmacist's check. Every warning tells the person to ask their doctor or
/// pharmacist and never to stop a medicine on their own.

/// Brand and common names mapped to the medicine inside.
const _aliases = <String, String>{
  'thyronorm': 'levothyroxine', 'eltroxin': 'levothyroxine', 'thyrox': 'levothyroxine', 'levothyroxine': 'levothyroxine',
  'shelcal': 'calcium', 'calcium': 'calcium', 'calcimax': 'calcium', 'ccm': 'calcium',
  'ferrous': 'iron', 'iron': 'iron', 'livogen': 'iron', 'orofer': 'iron', 'autrin': 'iron',
  'pan ': 'pantoprazole', 'pan-d': 'pantoprazole', 'pantocid': 'pantoprazole', 'pantoprazole': 'pantoprazole',
  'omeprazole': 'omeprazole', 'omez': 'omeprazole', 'rabeprazole': 'rabeprazole', 'razo': 'rabeprazole',
  'telmisartan': 'telmisartan', 'telma': 'telmisartan', 'losartan': 'losartan', 'losar': 'losartan',
  'ramipril': 'ramipril', 'cardace': 'ramipril', 'enalapril': 'enalapril',
  'spironolactone': 'spironolactone', 'aldactone': 'spironolactone', 'potassium': 'potassium', 'potklor': 'potassium',
  'ibuprofen': 'ibuprofen', 'brufen': 'ibuprofen', 'combiflam': 'ibuprofen', 'diclofenac': 'diclofenac', 'voveran': 'diclofenac',
  'naproxen': 'naproxen', 'aspirin': 'aspirin', 'ecosprin': 'aspirin', 'disprin': 'aspirin',
  'clopidogrel': 'clopidogrel', 'clopilet': 'clopidogrel', 'warfarin': 'warfarin', 'acitrom': 'acenocoumarol',
  'atorvastatin': 'atorvastatin', 'atorva': 'atorvastatin', 'rosuvastatin': 'rosuvastatin', 'rosuvas': 'rosuvastatin',
  'simvastatin': 'simvastatin', 'clarithromycin': 'clarithromycin', 'claribid': 'clarithromycin',
  'azithromycin': 'azithromycin', 'azithral': 'azithromycin', 'azee': 'azithromycin',
  'ciprofloxacin': 'ciprofloxacin', 'ciplox': 'ciprofloxacin', 'levofloxacin': 'levofloxacin', 'levoflox': 'levofloxacin',
  'sildenafil': 'sildenafil', 'tadalafil': 'tadalafil', 'nitroglycerin': 'nitrate', 'isosorbide': 'nitrate', 'sorbitrate': 'nitrate',
  'metformin': 'metformin', 'glycomet': 'metformin',
};

/// "Thyronorm 50 mcg" → "levothyroxine" (null when it isn't one we know).
String? medicineKey(String name) {
  final n = ' ${name.toLowerCase()} ';
  for (final e in _aliases.entries) {
    if (n.contains(e.key.endsWith(' ') ? ' ${e.key}' : e.key)) return e.value;
  }
  return null;
}

/// How much a clash matters: spacing them out is enough, or a doctor should
/// decide.
enum Severity { space, ask }

class _Rule {
  const _Rule(this.a, this.b, this.severity, this.why, this.advice, {this.gapHours});
  final Set<String> a;
  final Set<String> b;
  final Severity severity;
  final String why;
  final String advice;

  /// Fine when taken at least this far apart.
  final int? gapHours;
}

const _ppi = {'pantoprazole', 'omeprazole', 'rabeprazole'};
const _nsaid = {'ibuprofen', 'diclofenac', 'naproxen'};
const _bpKidney = {'telmisartan', 'losartan', 'ramipril', 'enalapril'};
const _blood = {'aspirin', 'clopidogrel', 'warfarin', 'acenocoumarol'};

const _rules = <_Rule>[
  _Rule({'levothyroxine'}, {'calcium', 'iron'}, Severity.space,
      'Calcium and iron stop the thyroid tablet from being absorbed.', 'Keep them at least 4 hours apart.',
      gapHours: 4),
  _Rule({'levothyroxine'}, _ppi, Severity.ask, 'Acid tablets can lower how much thyroid medicine the body takes in.',
      'Mention it at the next visit; the thyroid level may need a check.'),
  _Rule({'ciprofloxacin', 'levofloxacin'}, {'calcium', 'iron'}, Severity.space,
      'Calcium and iron block this antibiotic from working fully.', 'Take the antibiotic 2 hours before or 6 hours after.',
      gapHours: 2),
  _Rule(_bpKidney, {'potassium', 'spironolactone'}, Severity.ask, 'Together they can push potassium too high.',
      'Ask the doctor before taking both.'),
  _Rule(_bpKidney, _nsaid, Severity.ask, 'Painkillers like these can raise blood pressure and strain the kidneys.',
      'Paracetamol is usually safer for pain; ask the doctor.'),
  _Rule({'atorvastatin', 'simvastatin', 'rosuvastatin'}, {'clarithromycin'}, Severity.ask,
      'This antibiotic raises statin levels and the risk of muscle damage.', 'Ask the doctor; the statin is often paused for a few days.'),
  _Rule({'atorvastatin', 'simvastatin'}, {'azithromycin'}, Severity.ask, 'Rarely, together they cause muscle pain.',
      'Tell the doctor about any unexplained muscle pain or weakness.'),
  _Rule(_blood, _nsaid, Severity.ask, 'Together they raise the risk of stomach bleeding.', 'Ask the doctor before taking a painkiller.'),
  _Rule({'warfarin', 'acenocoumarol'}, {'aspirin', 'clopidogrel'}, Severity.ask, 'Together they raise the risk of bleeding.',
      'Only take both if a doctor prescribed them together.'),
  _Rule({'sildenafil', 'tadalafil'}, {'nitrate'}, Severity.ask, 'Together they can drop blood pressure dangerously.',
      'Never take both; speak to a doctor first.'),
  _Rule({'clopidogrel'}, {'omeprazole'}, Severity.ask, 'Omeprazole can make clopidogrel work less well.',
      'Ask the doctor; pantoprazole is often used instead.'),
];

/// One clash found between two medicines.
class Interaction {
  const Interaction(this.first, this.second, this.severity, this.why, this.advice, {this.gapNow});
  final String first;
  final String second;
  final Severity severity;
  final String why;
  final String advice;

  /// Hours between the two in today's schedule, when we know it.
  final double? gapNow;

  String get pair => '$first + $second';
}

/// A medicine with when it's taken today (if scheduled).
typedef MedTime = ({String name, DateTime? at});

/// The clashes among [meds]. Pairs scheduled far enough apart are left out.
List<Interaction> checkInteractions(List<MedTime> meds) {
  final out = <Interaction>[];
  final seen = <String>{};
  for (var i = 0; i < meds.length; i++) {
    for (var j = i + 1; j < meds.length; j++) {
      final a = medicineKey(meds[i].name), b = medicineKey(meds[j].name);
      if (a == null || b == null || a == b) continue;
      for (final r in _rules) {
        final MedTime x, y;
        if (r.a.contains(a) && r.b.contains(b)) {
          (x, y) = (meds[i], meds[j]);
        } else if (r.a.contains(b) && r.b.contains(a)) {
          (x, y) = (meds[j], meds[i]);
        } else {
          continue;
        }
        double? gap;
        if (x.at != null && y.at != null) gap = (x.at!.difference(y.at!).inMinutes.abs()) / 60;
        if (r.gapHours != null && gap != null && gap >= r.gapHours!) continue;
        final key = '${_short(x.name)}|${_short(y.name)}';
        if (!seen.add(key)) continue;
        out.add(Interaction(_short(x.name), _short(y.name), r.severity, r.why, r.advice, gapNow: gap));
      }
    }
  }
  out.sort((p, q) => q.severity.index - p.severity.index);
  return out;
}

/// "Thyronorm 50 mcg" → "Thyronorm".
String _short(String name) => name.split(RegExp(r' \d')).first.trim();
