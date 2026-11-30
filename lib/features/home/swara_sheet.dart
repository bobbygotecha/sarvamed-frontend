import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/icons/sm_icon.dart';
import '../../core/theme/text_style.dart';
import '../../core/theme/tokens.dart';
import '../../dc/dc_screen.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/swara.dart';

const _white = Color(0xFFFFFFFF);

class _Suggestion {
  const _Suggestion(this.question, this.answer, this.action);

  final String question;
  final String answer;
  final String action;
}

const _suggestions = <_Suggestion>[
  _Suggestion(
    'When is Papa’s next dose?',
    'Papa’s next dose is Metformin 500 mg at 8:00 PM, after dinner. I’ll remind him 10 minutes before.',
    'View Papa’s schedule',
  ),
  _Suggestion(
    'Explain Maa’s latest report',
    'Maa’s Vitamin D is on the low side. Everything else is in the normal range. Want to see the full analysis?',
    'Open the analysis',
  ),
  _Suggestion(
    'Reorder Papa’s BP medicines',
    'Papa’s last order had Telmisartan 40 mg and Atorvastatin 10 mg. Shall I add both to your cart?',
    'Add to cart',
  ),
  _Suggestion(
    'Find a skin doctor today',
    'Two dermatologists have video slots today. The earliest is at 6:30 PM.',
    'See doctors',
  ),
];

class _Msg {
  const _Msg({required this.text, this.me = false, this.action});

  final String text;
  final bool me;
  final String? action;
}

/// The "Ask Swara" chat sheet. Answers are canned until the assistant
/// endpoints (`/assistant/...`) are connected.
Future<void> showSwaraSheet(BuildContext context, {required String firstName}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x730A1628),
    builder: (_) => _SwaraSheet(firstName: firstName),
  );
}

class _SwaraSheet extends StatefulWidget {
  const _SwaraSheet({required this.firstName});

  final String firstName;

  @override
  State<_SwaraSheet> createState() => _SwaraSheetState();
}

class _SwaraSheetState extends State<_SwaraSheet> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final _msgs = <_Msg>[];
  bool _typing = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _ask(String q, _Suggestion? hit) {
    setState(() {
      _msgs.add(_Msg(text: q, me: true));
      _typing = true;
      _text.clear();
    });
    _toEnd();
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1100), () {
      if (!mounted) return;
      setState(() {
        _typing = false;
        _msgs.add(hit != null
            ? _Msg(text: hit.answer, action: hit.action)
            : const _Msg(
                text: 'I can help with that. I’ve shared it with our pharmacist too, '
                    'and they’ll reply here within a few minutes.'));
      });
      _toEnd();
    });
  }

  void _toEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _send() {
    final t = _text.text.trim();
    if (t.isNotEmpty) _ask(t, null);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final height = (media.size.height * 0.85).clamp(0.0, 640.0).toDouble();
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: Container(
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: const BoxDecoration(
          color: SmColors.pearl,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: [BoxShadow(color: Color(0x400A1628), blurRadius: 50, offset: Offset(0, -20))],
        ),
        child: Column(
          children: [
            _header(context),
            Expanded(child: _body()),
            _composer(media.viewPadding.bottom),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment(-0.34, -0.94),
          end: Alignment(0.34, 0.94),
          colors: [SmColors.sapphire, SmColors.midnight],
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: const Color(0x4DFFFFFF),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Row(
            children: [
              const SwaraAvatar(size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Swara', style: smStyle(18, FontWeight.w800, _white)),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0xFF3FBF7F),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text('Your family’s health assistant',
                              overflow: TextOverflow.ellipsis,
                              style: smStyle(12, FontWeight.w400, SmColors.platinum)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Pressable(
                scale: 0.94,
                semanticsLabel: 'Close',
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0x14FFFFFF),
                    border: Border.all(color: const Color(0x38FFFFFF)),
                  ),
                  child: const Center(child: SmIcon(SmIcons.close, size: 18)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _body() {
    final empty = _msgs.isEmpty;
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      children: [
        _bubble(
          const _Msg(
            text: 'Hi {name}! I can help with medicines, dose reminders and reports for '
                'everyone in your family. What would you like to know?',
          ),
          name: widget.firstName,
        ),
        for (final m in _msgs) ...[
          const SizedBox(height: 10),
          _bubble(m),
        ],
        if (_typing) ...[
          const SizedBox(height: 10),
          const Align(alignment: Alignment.centerLeft, child: _TypingDots()),
        ],
        if (empty) ...[
          const SizedBox(height: 16),
          Text('TRY ASKING',
              style: smStyle(11, FontWeight.w800, const Color(0xFF5A6B84), ls: 0.12)),
          const SizedBox(height: 10),
          for (final s in _suggestions)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Pressable(
                  scale: 0.97,
                  onTap: () => _ask(s.question, s),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 40),
                    padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
                    decoration: BoxDecoration(
                      color: _white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFDCE6F3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: SmColors.careTealTint,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Center(child: SmIcon(SmIcons.chipClock, size: 14)),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(s.question,
                              style: smStyle(13.5, FontWeight.w700, SmColors.sapphire)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _bubble(_Msg m, {String? name}) {
    final maxW = MediaQuery.sizeOf(context).width * (m.me ? 0.8 : 0.84);
    final text = name == null ? m.text : m.text.replaceAll('{name}', name);
    return Align(
      alignment: m.me ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxW),
        child: Container(
          padding: m.me ? const EdgeInsets.all(14) : const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: m.me ? null : _white,
            gradient: m.me
                ? const LinearGradient(
                    begin: Alignment(-0.5, -0.87),
                    end: Alignment(0.5, 0.87),
                    colors: [Color(0xFF2C5A97), SmColors.sapphire],
                  )
                : null,
            borderRadius: m.me
                ? const BorderRadius.only(
                    topLeft: Radius.circular(18),
                    topRight: Radius.circular(6),
                    bottomLeft: Radius.circular(18),
                    bottomRight: Radius.circular(18),
                  )
                : const BorderRadius.only(
                    topLeft: Radius.circular(6),
                    topRight: Radius.circular(18),
                    bottomLeft: Radius.circular(18),
                    bottomRight: Radius.circular(18),
                  ),
            boxShadow: m.me
                ? null
                : const [BoxShadow(color: Color(0x0F10243E), blurRadius: 14, offset: Offset(0, 4))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(text,
                  style: smStyle(14, FontWeight.w400, m.me ? _white : SmColors.textPrimary,
                      height: m.me ? 1.45 : 1.5)),
              if (m.action != null) ...[
                const SizedBox(height: 10),
                Pressable(
                  scale: 0.98,
                  onTap: () {
                    final root = Navigator.of(context, rootNavigator: true).context;
                    Navigator.of(context).pop();
                    dcNavigate(root, _actionScreen(m.action!));
                  },
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.fromLTRB(14, 0, 12, 0),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF1FB),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(m.action!,
                              style: smStyle(13, FontWeight.w800, SmColors.sapphire)),
                        ),
                        const SmIcon(SmIcons.sheetArrow, size: 16),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _composer(double bottomInset) {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 10, 16, 22 + (bottomInset > 22 ? bottomInset - 22 : 0)),
      decoration: const BoxDecoration(
        color: _white,
        border: Border(top: BorderSide(color: SmColors.mist)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: TextField(
                    controller: _text,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    style: smStyle(14, FontWeight.w400, SmColors.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'Ask about a medicine, dose or report',
                      hintStyle: smStyle(14, FontWeight.w400, SmColors.textMuted),
                      filled: true,
                      fillColor: SmColors.pearl,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: Color(0xFFDCE6F3)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: Color(0xFFDCE6F3)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: SmColors.sapphire, width: 2),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Pressable(
                scale: 0.95,
                semanticsLabel: 'Send',
                onTap: _send,
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: const LinearGradient(
                      begin: Alignment(-0.5, -0.87),
                      end: Alignment(0.5, 0.87),
                      colors: [Color(0xFF2C5A97), SmColors.sapphire],
                    ),
                  ),
                  child: const Center(child: SmIcon(SmIcons.send, size: 20)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Swara can make mistakes. For medical decisions, check with your doctor or pharmacist.',
            textAlign: TextAlign.center,
            style: smStyle(11, FontWeight.w400, SmColors.textMuted, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 1));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started && !SmMotion.reduced(context)) {
      _started = true;
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Swara is typing',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: const BoxDecoration(
          color: _white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(6),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(18),
          ),
        ),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : 5),
                  child: _dot(i),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dot(int i) {
    final p = _started ? (_c.value - i * 0.15) % 1.0 : 0.0;
    final bump = p < 0.4 ? (1 - (p - 0.2).abs() / 0.2).clamp(0.0, 1.0) : 0.0;
    return Opacity(
      opacity: 0.35 + 0.65 * bump,
      child: Transform.translate(
        offset: Offset(0, -4 * bump),
        child: Container(
          width: 6,
          height: 6,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: SmColors.textMuted),
        ),
      ),
    );
  }
}

String _actionScreen(String action) {
  switch (action) {
    case 'View Papa’s schedule':
      return 'DoseTracker';
    case 'Open the analysis':
      return 'Analysis';
    case 'Add to cart':
      return 'RxCart';
    case 'See doctors':
      return 'DocList';
    default:
      return 'Pharmacy';
  }
}
