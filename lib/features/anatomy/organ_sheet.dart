import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../dc/dc_screen.dart';
import 'anatomy_report.dart';

const _navy = Color(0xFF193A65);
const _ink = Color(0xFF10243E);
const _muted = Color(0xFF5B6B82);
const _line = Color(0xFFE1E7F0);

({Color bg, Color fg, String text}) _flag(String flag) => switch (flag) {
      'critical' => (bg: const Color(0xFFFBE4E3), fg: const Color(0xFFA12622), text: 'Critical'),
      'high' => (bg: const Color(0xFFFFF0DE), fg: const Color(0xFF995800), text: 'High'),
      'low' => (bg: const Color(0xFFFFF0DE), fg: const Color(0xFF995800), text: 'Low'),
      _ => (bg: const Color(0xFFE3F5EC), fg: const Color(0xFF1E6B45), text: 'Normal'),
    };

Color _toneColor(String tone) => switch (tone) {
      'bad' => const Color(0xFFD9534F),
      'warn' => const Color(0xFFE58F45),
      'ok' => const Color(0xFF2F9E6E),
      _ => const Color(0xFF93A7C4),
    };

/// The results behind one organ on the 3D body.
Future<void> showOrganSheet(BuildContext context, OrganReport r) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x5210243E),
    builder: (_) => _OrganSheet(report: r),
  );
}

class _OrganSheet extends StatelessWidget {
  const _OrganSheet({required this.report});
  final OrganReport report;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    final needs = report.findings.any((f) => f.flag != 'normal');
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.82),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: [BoxShadow(color: Color(0x3310243E), blurRadius: 40, offset: Offset(0, -8))],
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(width: 40, height: 4, decoration: BoxDecoration(color: _line, borderRadius: BorderRadius.circular(2))),
              ),
              const SizedBox(height: 18),
              Row(children: [
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(color: _toneColor(report.tone), shape: BoxShape.circle, boxShadow: [
                    BoxShadow(color: _toneColor(report.tone).withOpacity(0.35), blurRadius: 0, spreadRadius: 5),
                  ]),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(report.label,
                      style: const TextStyle(
                          fontFamily: 'PlusJakartaSans', fontSize: 22, fontWeight: FontWeight.w800, color: _ink, letterSpacing: -0.4)),
                ),
              ]),
              if (report.headline != null) ...[
                const SizedBox(height: 6),
                Text(report.headline!,
                    style: const TextStyle(
                        fontFamily: 'PlusJakartaSans', fontSize: 14, fontWeight: FontWeight.w600, color: _muted, height: 1.4)),
              ],
              const SizedBox(height: 16),
              for (final f in report.findings) _FindingCard(f),
              const SizedBox(height: 4),
              Text(
                needs ? 'Values outside the range are worth discussing with a doctor.' : 'Everything here is within the usual range.',
                style:
                    const TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 12, fontWeight: FontWeight.w500, color: _muted, height: 1.45),
              ),
              const SizedBox(height: 4),
              const Text('Not medical advice.', style: TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 11, color: Color(0xFF93A3B8))),
              if (needs) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _navy,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      textStyle: const TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    onPressed: () {
                      Navigator.of(context).pop();
                      dcNavigate(context, 'DocHome');
                    },
                    child: const Text('Talk to a doctor'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FindingCard extends StatelessWidget {
  const _FindingCard(this.f);
  final Finding f;

  @override
  Widget build(BuildContext context) {
    final fl = _flag(f.flag);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0xFFF7F9FC), borderRadius: BorderRadius.circular(18), border: Border.all(color: _line)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(f.name, style: const TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 13, fontWeight: FontWeight.w700, color: _muted)),
            const SizedBox(height: 4),
            Text.rich(TextSpan(children: [
              TextSpan(
                  text: f.value,
                  style: const TextStyle(
                      fontFamily: 'PlusJakartaSans', fontSize: 24, fontWeight: FontWeight.w800, color: _ink, letterSpacing: -0.5)),
              if (f.unit.isNotEmpty)
                TextSpan(
                    text: ' ${f.unit}',
                    style: const TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 12, fontWeight: FontWeight.w600, color: _muted)),
            ])),
            if (f.range.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text('Usual range ${f.range}',
                  style: const TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 11, fontWeight: FontWeight.w500, color: _muted)),
            ],
          ]),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(color: fl.bg, borderRadius: BorderRadius.circular(999)),
          child: Text(fl.text, style: TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 12, fontWeight: FontWeight.w800, color: fl.fg)),
        ),
      ]),
    );
  }
}
