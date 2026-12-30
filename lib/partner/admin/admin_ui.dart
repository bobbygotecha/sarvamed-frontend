import 'dart:async';

import 'package:flutter/material.dart';

import '../../native/kit/kit.dart';
import '../partner_layout.dart';

/// Shared pieces of the admin screens.

/// A page of the admin screens: a title row with actions, then the body.
class AdminPage extends StatelessWidget {
  const AdminPage({super.key, required this.title, required this.child, this.actions = const [], this.subtitle});
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(title, size: 28, w: 800),
                if (subtitle != null) T(subtitle!, size: 13, color: kSub),
              ]),
            ),
            ...actions,
          ]),
        ),
        Expanded(child: child),
      ]);
}

/// One number on the Today page.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.icon, this.alert = false, this.onTap});
  final String label;
  final String value;
  final IconData? icon;
  final bool alert;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Card2(
          color: alert ? kRedTint : Colors.white,
          border: alert ? Border.all(color: kRed, width: 1.5) : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (icon != null) ...[Icon(icon, size: 18, color: alert ? kRed : kSapphire), const SizedBox(width: 6)],
              Expanded(child: T(label, size: 13, w: 700, color: alert ? kRed : kSub, ellipsis: true)),
            ]),
            const SizedBox(height: 8),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: T(value, size: 26, w: 800, color: alert ? kRed : kInk)),
          ]),
        ),
      );
}

/// A search box that searches as you type (after a short pause).
class AdminSearchField extends StatefulWidget {
  const AdminSearchField({super.key, required this.hint, required this.onSearch, this.initial = ''});
  final String hint;
  final String initial;
  final ValueChanged<String> onSearch;

  @override
  State<AdminSearchField> createState() => _AdminSearchFieldState();
}

class _AdminSearchFieldState extends State<AdminSearchField> {
  late final _c = TextEditingController(text: widget.initial);
  Timer? _wait;

  @override
  void didUpdateWidget(AdminSearchField old) {
    super.didUpdateWidget(old);
    // The filters were cleared elsewhere.
    if (widget.initial.isEmpty && old.initial.isNotEmpty) _c.clear();
  }

  @override
  void dispose() {
    _wait?.cancel();
    _c.dispose();
    super.dispose();
  }

  void _changed(String v) {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 400), () => widget.onSearch(v.trim()));
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _c,
        onChanged: _changed,
        onSubmitted: (v) {
          _wait?.cancel();
          widget.onSearch(v.trim());
        },
        textInputAction: TextInputAction.search,
        style: ts(size: 15, w: 600),
        decoration: InputDecoration(
          isDense: true,
          hintText: tr(widget.hint),
          prefixIcon: const Icon(Icons.search_rounded, color: kMuted),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kBorder)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kBorder)),
        ),
      );
}

/// A round chip that filters a list.
class AdminChip extends StatelessWidget {
  const AdminChip({super.key, required this.label, required this.selected, required this.onTap, this.count, this.alert = false, this.onClear});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;
  final bool alert;

  /// Shows an × that removes the filter.
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            height: 36,
            padding: EdgeInsets.only(left: 14, right: onClear == null ? 14 : 6),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? kSapphire : Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: selected ? kSapphire : (alert ? kRed : kBorder)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              T(label, size: 14, w: 700, color: selected ? Colors.white : (alert ? kRed : kInk)),
              if (count != null && count! > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(color: alert ? kRed : (selected ? kWhite16 : kBlueTint), borderRadius: BorderRadius.circular(999)),
                  child: T('$count', size: 12, w: 800, color: alert || selected ? Colors.white : kSapphire),
                ),
              ],
              if (onClear != null)
                GestureDetector(
                  onTap: onClear,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Icon(Icons.close_rounded, size: 18, color: selected ? Colors.white : kSub),
                  ),
                ),
            ]),
          ),
        ),
      );
}

/// "Page 2 of 5" with back and next.
class PagerBar extends StatelessWidget {
  const PagerBar({super.key, required this.page, required this.pages, required this.onPage});
  final int page;
  final int pages;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    if (pages <= 1) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton(
          tooltip: tr('Previous page'),
          onPressed: page > 1 ? () => onPage(page - 1) : null,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        T(tr('Page {0} of {1}').replaceAll('{0}', '$page').replaceAll('{1}', '$pages'), size: 14, w: 700, color: kSub),
        IconButton(
          tooltip: tr('Next page'),
          onPressed: page < pages ? () => onPage(page + 1) : null,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ]),
    );
  }
}

/// A label and its value on one line (wraps when long).
class KV extends StatelessWidget {
  const KV(this.label, this.value, {super.key, this.color = kInk});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 130, child: T(label, size: 13, w: 700, color: kSub)),
          Expanded(child: T(value.isEmpty ? '—' : value, size: 14, w: 600, color: color, lh: 1.35)),
        ]),
      );
}

/// A white card with a small heading.
class AdminSection extends StatelessWidget {
  const AdminSection({super.key, required this.title, required this.child, this.trailing});
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Card2(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Label(title, trailing: trailing),
          const SizedBox(height: 8),
          child,
        ]),
      );
}

/// A coloured status word.
class AdminStatusPill extends StatelessWidget {
  const AdminStatusPill(this.text, {super.key, this.tone = Tone.blue});
  final String text;
  final Tone tone;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(11)),
        child: T(text, size: 11, w: 700, color: tone.fg, lh: 1.3),
      );
}

/// The tone of an order status.
Tone statusTone(String status) => switch (status) {
      'delivered' => Tone.green,
      'cancelled' || 'rejected' || 'declined' || 'delivery_failed' => Tone.red,
      'uploaded' || 'verified' || 'quoted' || 'approved' => Tone.amber,
      _ => Tone.blue,
    };

/// A time the way the admin reads it: "14:05" today, "24/12 14:05" before.
String adminTime(DateTime? t, DateTime now) {
  if (t == null) return '—';
  final l = t.toLocal();
  final n = now.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  final hm = '${two(l.hour)}:${two(l.minute)}';
  if (l.year == n.year && l.month == n.month && l.day == n.day) return hm;
  return '${two(l.day)}/${two(l.month)} $hm';
}

/// How long ago, in words: "5 min", "2 h 10 min".
String adminAgo(DateTime? t, DateTime now) {
  if (t == null) return '';
  final m = now.toUtc().difference(t.toUtc()).inMinutes;
  if (m < 1) return tr('Just now');
  if (m < 60) return tr('{0} min').replaceAll('{0}', '$m');
  if (m < 60 * 24) return tr('{0} h {1} min').replaceAll('{0}', '${m ~/ 60}').replaceAll('{1}', '${m % 60}');
  return tr('{0} days').replaceAll('{0}', '${m ~/ (60 * 24)}');
}

/// A sheet that says what is about to happen and asks to go ahead. Every
/// admin action goes through one. Returns true to go ahead.
Future<bool> showAdminConfirm(
  BuildContext context, {
  required String title,
  required String message,
  List<(String, String)> rows = const [],
  required String action,
  bool destructive = false,
}) async {
  final r = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          T(title, size: 20, w: 800),
          const SizedBox(height: 6),
          T(message, size: 14, lh: 1.4, color: kSub),
          if (rows.isNotEmpty) ...[
            const SizedBox(height: 12),
            Card2(
              color: kBlueTint,
              shadow: null,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Column(children: [for (final r in rows) KV(r.$1, r.$2)]),
            ),
          ],
          const SizedBox(height: 20),
          PrimaryButton(action, color: destructive ? kRed : null, onTap: () => Navigator.of(c).pop(true)),
          LinkButton('Go back', onTap: () => Navigator.of(c).pop(false)),
        ]),
      ),
    ),
  );
  return r ?? false;
}

/// A form in a sheet (at most 640 px wide on the website). [body] builds
/// the fields; [onSave] returns true when the sheet can close.
Future<bool> showAdminForm(
  BuildContext context, {
  required String title,
  required Widget Function(BuildContext, StateSetter) body,
  required String action,
  required Future<bool> Function() onSave,
}) async {
  final r = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => _AdminFormSheet(title: title, body: body, action: action, onSave: onSave),
  );
  return r ?? false;
}

class _AdminFormSheet extends StatefulWidget {
  const _AdminFormSheet({required this.title, required this.body, required this.action, required this.onSave});
  final String title;
  final Widget Function(BuildContext, StateSetter) body;
  final String action;
  final Future<bool> Function() onSave;

  @override
  State<_AdminFormSheet> createState() => _AdminFormSheetState();
}

class _AdminFormSheetState extends State<_AdminFormSheet> {
  bool _busy = false;

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await widget.onSave();
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: T(widget.title, size: 20, w: 800)),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: StatefulBuilder(builder: widget.body),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: SafeArea(top: false, child: PrimaryButton(widget.action, loading: _busy, onTap: _save)),
            ),
          ]),
        ),
      );
}

/// A switch with a label, for forms.
class AdminSwitchRow extends StatelessWidget {
  const AdminSwitchRow({super.key, required this.label, required this.value, required this.onChanged, this.note});
  final String label;
  final String? note;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(label, size: 15, w: 700),
              if (note != null) T(note!, size: 13, color: kSub, lh: 1.35),
            ]),
          ),
          NSwitch(value: value, onChanged: onChanged),
        ]),
      );
}

/// The list column of a two-pane page: as wide as the pharmacy queue.
const kAdminListWidth = 460.0;

/// Whether the admin screens show the list and the open item side by side.
bool adminTwoPane(BuildContext context) => partnerTwoPane(context);
