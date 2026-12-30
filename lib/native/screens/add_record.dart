import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/data/api_exception.dart';
import '../../core/device/media.dart';
import '../../core/device/upload.dart';
import '../../core/live_config.dart';
import '../../core/providers.dart';
import '../data/family.dart';
import '../data/lab_results.dart';
import '../data/records.dart';
import '../data/session.dart';
import '../kit/fields.dart';
import '../kit/kit.dart';
import '../kit/pickers.dart';
import '../nav.dart';

/// The kinds of document Records keeps (the server's names), as people say them.
const _kinds = {
  'prescription': 'Prescription',
  'lab_report': 'Lab report',
  'scan': 'Scan or X-ray',
  'discharge': 'Discharge summary',
  'other': 'Other',
};

/// Saves a document to Records without ordering anything: an old
/// prescription, a lab report, a scan. Each page is kept as its own record.
class AddRecordScreen extends ConsumerStatefulWidget {
  const AddRecordScreen({super.key});

  @override
  ConsumerState<AddRecordScreen> createState() => _AddRecordScreenState();
}

class _AddRecordScreenState extends ConsumerState<AddRecordScreen> {
  static const _maxPages = 5;

  final _pages = <PickedPage>[];
  final _title = TextEditingController();
  String _kind = 'prescription';
  int? _who;
  DateTime _date = DateTime.now();
  bool _titleEdited = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    // Opened to add a lab report (from an empty Health insights screen).
    final start = addRecordStartKind;
    if (start != null && _kinds.containsKey(start)) _kind = start;
    _who = addRecordStartMember;
    addRecordStartKind = null;
    addRecordStartMember = null;
    _title.text = _kinds[_kind]!;
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _add(PageSource source) async {
    final got = await pickPages(source, max: _maxPages - _pages.length);
    if (got.isEmpty || !mounted) return;
    HapticFeedback.selectionClick();
    setState(() => _pages.addAll(got.take(_maxPages - _pages.length)));
  }

  Future<void> _addMore() async {
    final pick = await pickOne(context, 'Add a page', const ['Scan', 'Photos', 'PDF'], actionSheet: true);
    final source = switch (pick) { 'Scan' => PageSource.camera, 'Photos' => PageSource.gallery, 'PDF' => PageSource.pdf, _ => null };
    if (source != null) await _add(source);
  }

  Future<void> _pickDate() async {
    final d = await pickDate(context, title: 'Date on the document', initial: _date, max: DateTime.now());
    if (d != null && mounted) setState(() => _date = d);
  }

  Future<void> _save() async {
    final who = _who;
    if (_pages.isEmpty || who == null || _title.text.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      final api = ref.read(apiClientProvider);
      final keys = await Uploader(api).upload(_pages, purpose: 'record');
      final title = _title.text.trim();
      final member = (ref.read(familyProvider).valueOrNull ?? const <Member>[]).where((m) => m.id == who).firstOrNull;
      final name = member?.name ?? '';
      final saved = <Map<String, dynamic>>[];
      // A lab report is one record with all its pages (the server keeps up
      // to 10), so it is read as one report. Other documents keep a record a page.
      final together = _kind == 'lab_report' && keys.length > 1;
      if (together) {
        if (!mounted) return;
        final r = await withHealthPermission(context, ref, who, name, () => api.send('POST', '/records', body: {
          'fileKey': keys.first,
          'fileKeys': keys,
          'familyMemberId': who,
          'kind': _kind,
          'title': title,
          'recordDate': DateFormat('yyyy-MM-dd').format(_date),
        }));
        if (r is Map && r['id'] != null) saved.add(Map<String, dynamic>.from(r));
      }
      for (var i = 0; !together && i < keys.length; i++) {
        if (!mounted) return;
        final r = await withHealthPermission(context, ref, who, name, () => api.send('POST', '/records', body: {
          'fileKey': keys[i],
          'familyMemberId': who,
          'kind': _kind,
          'title': keys.length > 1 ? '$title · page ${i + 1}' : title, // i18n: keep
          'recordDate': DateFormat('yyyy-MM-dd').format(_date),
        }));
        if (r is Map && r['id'] != null) saved.add(Map<String, dynamic>.from(r));
      }
      ref.invalidate(recordsProvider);
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      // A lab report is read by the server after upload: wait for it, then
      // open the analysis (or say kindly why it couldn't be read).
      final live = !ref.read(sampleModeProvider);
      if (live && _kind == 'lab_report' && saved.isNotEmpty && ref.read(liveConfigProvider).on(Feature.healthInsights)) {
        analysisMemberId = who;
        analysingRecordIds = [for (final r in saved) '${r['id']}'];
        analysingTitle = title;
        analysingWho = member == null ? '' : memberName({'relation': member.relation, 'name': member.name});
        analysingForce = false;
        viewedRecord = HealthRecord.fromJson({'type': 'lab_report', 'familyMemberId': who, 'title': title, ...saved.first});
        replace(context, 'Analysing');
        return;
      }
      toast(context, 'Saved to Records');
      back(context);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      // A family member's health data needs their OK before it's kept.
      // No permission given: nothing is kept for them.
      toast(context, e.code == 'member_consent_required' ? 'Not saved: their health details need their permission' : friendlyError(e));
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      toast(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final family = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
    final people = [...family.where((m) => m.isSelf), ...family.where((m) => !m.isSelf)];
    _who ??= people.firstOrNull?.id;
    final ready = _pages.isNotEmpty && _who != null && _title.text.trim().isNotEmpty;

    return NScreen(
      headerHeight: 84,
      header: const TopBar(title: 'Save to Records', titleSize: 19, sub: 'Keep a document without ordering'),
      bottom: BottomBar(
        child: PrimaryButton('Save to Records', enabled: ready, loading: _saving, onTap: _save),
      ),
      slivers: [
        box(const Label('THE DOCUMENT'), t: 8),
        if (_pages.isEmpty)
          box(
            Row(children: [
              _source(PageSource.camera, 'k54929a', 'Scan'),
              const SizedBox(width: 10),
              _source(PageSource.gallery, 'kbc8ea8', 'Photos'),
              const SizedBox(width: 10),
              _source(PageSource.pdf, 'k84b50d', 'PDF'),
            ]),
            t: 10,
          )
        else
          SliverToBoxAdapter(
            child: SizedBox(
              height: 150,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                children: [
                  for (var i = 0; i < _pages.length; i++) ...[_thumb(i), const SizedBox(width: 10)],
                  if (_pages.length < _maxPages)
                    Tap(
                      scale: 0.95,
                      onTap: _addMore,
                      child: const Dashed(
                        fill: Colors.white,
                        child: SizedBox(
                          width: 96,
                          height: 130,
                          child: Center(child: T('+ Page', size: 14, w: 700, color: kSapphire)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        box(const Label('WHAT IS IT'), t: 22),
        box(
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in _kinds.entries)
              Choice(e.value, selected: _kind == e.key, onTap: () {
                setState(() {
                  _kind = e.key;
                  if (!_titleEdited) _title.text = tr(e.value);
                });
              }),
          ]),
          t: 10,
        ),
        box(const Label('FOR'), t: 22),
        box(
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in people)
              Choice(memberName({'relation': m.relation, 'name': m.name}), selected: _who == m.id, onTap: () => setState(() => _who = m.id)),
          ]),
          t: 10,
        ),
        box(
          NField(
            label: 'Title',
            controller: _title,
            hint: 'For example: Blood test, March',
            onChanged: (_) => setState(() => _titleEdited = true),
          ),
          t: 22,
        ),
        box(
          Card2(
            padding: EdgeInsets.zero,
            child: NRow(
              title: 'Date on the document',
              trailing: T(DateFormat('d MMM yyyy').format(_date), size: 15, w: 700, color: kSapphire),
              onTap: _pickDate,
            ),
          ),
          t: 14,
          b: 24,
        ),
      ],
    );
  }

  Widget _source(PageSource s, String icon, String title) => Expanded(
        child: Tap(
          scale: 0.96,
          onTap: () => _add(s),
          child: Card2(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
            child: Column(children: [
              IconTile(icon, size: 44, iconSize: 22, radius: 14),
              const SizedBox(height: 8),
              T(title, size: 14, w: 800),
            ]),
          ),
        ),
      );

  Widget _thumb(int i) {
    final p = _pages[i];
    return Stack(children: [
      Container(
        width: 96,
        height: 130,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: kFog, borderRadius: BorderRadius.circular(12), boxShadow: [sh(0, 4, 12, kInk06)]),
        child: p.isPdf
            ? const Center(child: T('PDF', size: 16, w: 800, color: kSapphire))
            : Image.file(File(p.path), fit: BoxFit.cover, cacheWidth: 300),
      ),
      Positioned(
        right: 4,
        top: 4,
        child: Tap(
          scale: 0.88,
          label: 'Remove page ${i + 1}',
          onTap: () => setState(() => _pages.removeAt(i)),
          child: Container(
            width: 26,
            height: 26,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: kInk82),
            child: const Icon(Icons.close_rounded, size: 16, color: Colors.white),
          ),
        ),
      ),
    ]);
  }
}
