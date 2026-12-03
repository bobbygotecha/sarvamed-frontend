import 'package:flutter/material.dart';

import '../../native/kit/kit.dart';
import '../../native/nav.dart';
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
      'warn' => kOrange,
      'ok' => const Color(0xFF2F9E6E),
      _ => kFaint,
    };

/// The results behind one organ on the 3D body.
Future<void> showOrganSheet(BuildContext context, OrganReport r) {
  return showAppSheet<void>(context, full: true, header: false, color: Colors.white, builder: (_, sc) => _OrganSheet(report: r, scroll: sc));
}

class _OrganSheet extends StatelessWidget {
  const _OrganSheet({required this.report, required this.scroll});
  final OrganReport report;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    final needs = report.findings.any((f) => f.flag != 'normal');
    return SizedBox.expand(
      child: DecoratedBox(
        decoration: const BoxDecoration(color: Colors.white),
        child: SingleChildScrollView(
          controller: scroll,
          padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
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
                  child: Text(tr(report.label),
                      style: const TextStyle(
                          fontFamily: 'PlusJakartaSans', fontFamilyFallback: kFontFallback, fontSize: 22, fontWeight: FontWeight.w800, color: _ink, letterSpacing: -0.4)),
                ),
              ]),
              if (report.headline != null) ...[
                const SizedBox(height: 6),
                Text(tr(report.headline!),
                    style: const TextStyle(
                        fontFamily: 'PlusJakartaSans', fontFamilyFallback: kFontFallback, fontSize: 14, fontWeight: FontWeight.w600, color: _muted, height: 1.4)),
              ],
              const SizedBox(height: 16),
              for (final f in report.findings) _FindingCard(f),
              const SizedBox(height: 4),
              Text(
                tr(needs ? 'Values outside the range are worth discussing with a doctor.' : 'Everything here is within the usual range.'),
                style:
                    const TextStyle(fontFamily: 'PlusJakartaSans', fontFamilyFallback: kFontFallback, fontSize: 12, fontWeight: FontWeight.w500, color: _muted, height: 1.45),
              ),
              const SizedBox(height: 4),
              Text(tr('Not medical advice.'), style: const TextStyle(fontFamily: 'PlusJakartaSans', fontFamilyFallback: kFontFallback, fontSize: 11, color: Color(0xFF93A3B8))),
              if (needs) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _navy,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      textStyle: const TextStyle(fontFamily: 'PlusJakartaSans', fontFamilyFallback: kFontFallback, fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    onPressed: () {
                      Navigator.of(context).pop();
                      go(context, 'DocHome');
                    },
                    child: Text(tr('Talk to a doctor')),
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
      decoration: BoxDecoration(color: kBgSoft, borderRadius: BorderRadius.circular(18), border: Border.all(color: _line)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(f.name), style: const TextStyle(fontFamily: 'PlusJakartaSans', fontFamilyFallback: kFontFallback, fontSize: 13, fontWeight: FontWeight.w700, color: _muted)),
            const SizedBox(height: 4),
            Text.rich(TextSpan(children: [
              TextSpan(
                  text: f.value,
                  style: const TextStyle(
                      fontFamily: 'PlusJakartaSans', fontFamilyFallback: kFontFallback, fontSize: 24, fontWeight: FontWeight.w800, color: _ink, letterSpacing: -0.5)),
              if (f.unit.isNotEmpty)
                TextSpan(
                    text: ' ${f.unit}',
                    style: const TextStyle(fontFamily: 'PlusJakartaSans', fontFamilyFallback: kFontFallback, fontSize: 12, fontWeight: FontWeight.w600, color: _muted)),
            ])),
            if (f.range.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(tr('Usual range ${f.range}'),
                  style: const TextStyle(fontFamily: 'PlusJakartaSans', fontFamilyFallback: kFontFallback, fontSize: 11, fontWeight: FontWeight.w500, color: _muted)),
            ],
          ]),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(color: fl.bg, borderRadius: BorderRadius.circular(999)),
          child: Text(fl.text, style: TextStyle(fontFamily: 'PlusJakartaSans', fontFamilyFallback: kFontFallback, fontSize: 12, fontWeight: FontWeight.w800, color: fl.fg)),
        ),
      ]),
    );
  }
}
