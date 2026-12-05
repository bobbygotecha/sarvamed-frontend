import 'dart:async';
import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/providers.dart';
import '../data/doses.dart';
import '../data/family.dart';
import '../data/meds.dart';
import '../kit/kit.dart';

/// The default dose times (Morning, Afternoon, Night) as HH:MM, from the
/// notification settings saved on the phone; the server copy loads there.
Map<String, String> savedDoseTimes(WidgetRef ref) {
  const fallback = {'morning': '09:00', 'afternoon': '14:00', 'night': '21:30'};
  try {
    final raw = ref.read(keyValueStoreProvider).getString('dose_times');
    if (raw == null) return fallback;
    final m = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    return {for (final k in fallback.keys) k: '${m[k] ?? fallback[k]}'};
  } catch (_) {
    return fallback;
  }
}

/// Puts a medicine on someone's schedule so its doses and reminders start:
/// what, for whom, how much, when, with food, and how many are left.
Future<bool> addToSchedule(BuildContext context, WidgetRef ref, {int? memberId, String? name, int? medicineId}) async {
  final family = ref.read(familyProvider).valueOrNull ?? const <Member>[];
  if (family.isEmpty) {
    toast(context, 'Add a family profile first');
    return false;
  }
  final ok = await showAppSheet<bool>(
    context,
    title: 'Add to dose reminders',
    color: Colors.white,
    builder: (c, sc) => _ScheduleForm(
      controller: sc,
      family: family,
      memberId: memberId ?? (family.where((m) => m.isSelf).firstOrNull ?? family.first).id,
      name: name,
      medicineId: medicineId,
      times: savedDoseTimes(ref),
    ),
  );
  if (ok == true && context.mounted) toast(context, 'Added. Reminders start from the next dose.');
  return ok == true;
}

class _ScheduleForm extends ConsumerStatefulWidget {
  const _ScheduleForm(
      {required this.controller, required this.family, required this.memberId, required this.times, this.name, this.medicineId});
  final ScrollController controller;
  final List<Member> family;
  final int memberId;
  final String? name;
  final int? medicineId;
  final Map<String, String> times;

  @override
  ConsumerState<_ScheduleForm> createState() => _ScheduleFormState();
}

class _ScheduleFormState extends ConsumerState<_ScheduleForm> {
  late final _name = TextEditingController(text: widget.name ?? '');
  final _left = TextEditingController();
  late int _who = widget.memberId;
  late int? _medId = widget.medicineId;
  String _dose = '1 tablet';
  final Set<String> _when = {'morning'};
  String _food = 'after';
  bool _saving = false;
  List<Map<String, dynamic>> _hits = const [];
  Timer? _search;

  @override
  void dispose() {
    _search?.cancel();
    _name.dispose();
    _left.dispose();
    super.dispose();
  }

  void _find(String q) {
    _medId = null;
    _search?.cancel();
    if (q.trim().length < 2) {
      setState(() => _hits = const []);
      return;
    }
    _search = Timer(const Duration(milliseconds: 300), () async {
      try {
        final r = await ref.read(apiClientProvider).getItems('/medicines', query: {'q': q.trim()});
        if (mounted && _name.text == q) setState(() => _hits = r.take(5).toList());
      } catch (_) {}
    });
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty || _when.isEmpty) return;
    setState(() => _saving = true);
    final now = DateTime.now();
    final left = int.tryParse(_left.text);
    try {
      await ref.read(apiClientProvider).send('POST', '/family-members/$_who/medications', body: {
        'name': name,
        if (_medId != null) 'medicineId': _medId,
        'dose': _dose,
        'withFood': _food,
        'times': [for (final k in const ['morning', 'afternoon', 'night']) if (_when.contains(k)) widget.times[k]],
        'startDate': '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
        if (left != null) 'stockRemaining': left,
        if (left != null) 'refillAlertAt': 6,
      });
      ref.invalidate(dosesProvider);
      ref.invalidate(scheduledMedsProvider);
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        toast(context, friendlyError(e));
      }
    }
  }

  String _time(String hhmm) {
    final p = hhmm.split(':');
    return fmtTime(TimeOfDay(hour: int.tryParse(p.first) ?? 9, minute: int.tryParse(p.last) ?? 0));
  }

  @override
  Widget build(BuildContext context) {
    final field = BoxDecoration(color: kField, borderRadius: BorderRadius.circular(14), border: Border.all(color: kBorderStrong));
    return SingleChildScrollView(
      controller: widget.controller,
      padding: sheetPad(context, top: 8).copyWith(bottom: 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Label('MEDICINE'),
        const SizedBox(height: 6),
        CupertinoTextField(
          scrollPadding: kFieldScrollPadding,
          controller: _name,
          autofocus: widget.name == null,
          placeholder: tr('Search or type the name'),
          onChanged: _find,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          style: ts(size: 16),
          decoration: field,
        ),
        for (final h in _hits)
          Tap(
            scale: 0.99,
            onTap: () => setState(() {
              _name.text = '${h['name']}';
              _medId = (h['id'] as num?)?.toInt();
              _hits = const [];
              if ('${h['form'] ?? ''}'.contains('capsule')) _dose = '1 capsule';
              if ('${h['form'] ?? ''}'.contains('syrup')) _dose = '5 ml';
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              child: Row(children: [
                const Sv('k10f0a7', size: 18),
                const SizedBox(width: 10),
                Expanded(child: T('${h['name']}', size: 15, w: 700, ellipsis: true)),
                if ('${h['packSize'] ?? ''}'.isNotEmpty) T('${h['packSize']}', size: 12, color: kSub),
              ]),
            ),
          ),
        const SizedBox(height: 16),
        if (widget.family.length > 1) ...[
          const Label('FOR'),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in widget.family) Choice(m.short, selected: _who == m.id, onTap: () => setState(() => _who = m.id)),
          ]),
          const SizedBox(height: 16),
        ],
        const Label('HOW MUCH'),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final d in const ['½ tablet', '1 tablet', '2 tablets', '1 capsule', '5 ml', '10 ml'])
            Choice(d, selected: _dose == d, onTap: () => setState(() => _dose = d)),
        ]),
        const SizedBox(height: 16),
        const Label('WHEN'),
        const SizedBox(height: 8),
        Row(children: [
          for (final (k, t) in const [('morning', 'Morning'), ('afternoon', 'Afternoon'), ('night', 'Night')]) ...[
            if (k != 'morning') const SizedBox(width: 8),
            Expanded(
              child: Tap(
                scale: 0.96,
                onTap: () => setState(() => _when.contains(k) ? _when.remove(k) : _when.add(k)),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: _when.contains(k) ? kBlueTint : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _when.contains(k) ? kSapphire : kChipLine, width: _when.contains(k) ? 1.5 : 1),
                  ),
                  child: Column(children: [
                    T(t, size: 14, w: 800, color: _when.contains(k) ? kSapphire : kInk),
                    T(_time(widget.times[k]!), size: 12, color: kSub),
                  ]),
                ),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 6),
        const T('Change these times in Notification settings.', size: 12, color: kSub),
        const SizedBox(height: 16),
        const Label('FOOD'),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (k, t) in const [('before', 'Before food'), ('after', 'After food'), ('any', 'Any time')])
            Choice(t, selected: _food == k, onTap: () => setState(() => _food = k)),
        ]),
        const SizedBox(height: 16),
        const Label('TABLETS LEFT (OPTIONAL)'),
        const SizedBox(height: 6),
        CupertinoTextField(
          scrollPadding: kFieldScrollPadding,
          controller: _left,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
          placeholder: tr('We remind you to refill before they run out'),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          style: ts(size: 16),
          decoration: field,
        ),
        const SizedBox(height: 22),
        ListenableBuilder(
          listenable: _name,
          builder: (_, __) => PrimaryButton('Add to reminders',
              enabled: _name.text.trim().isNotEmpty && _when.isNotEmpty, loading: _saving, onTap: _save),
        ),
      ]),
    );
  }
}
