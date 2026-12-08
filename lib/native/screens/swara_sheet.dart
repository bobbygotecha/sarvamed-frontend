import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/live_config.dart';
import '../../core/providers.dart';

import '../../core/icons/sm_icon.dart';
import '../nav.dart';
import '../kit/kit.dart';
import '../kit/swara.dart';

const _white = Colors.white;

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
  const _Msg({required this.text, this.me = false, this.action, this.link, this.fromServer = false});

  final String text;
  final bool me;
  final String? action;

  /// The reply button's `sarvamed://` deeplink, for replies from the server.
  final String? link;

  /// Server text is already in the user's language; don't run it through tr().
  final bool fromServer;
}

/// The "Ask Swara" chat sheet. On sample data the answers are canned; against
/// the server each question goes to `/swara/conversations/{id}/messages`.
Future<void> showSwaraSheet(BuildContext context, {required String firstName}) async {
  if (!liveConfigOf(context).on(Feature.swara)) return toast(context, 'Coming soon');
  HapticFeedback.selectionClick();
  return showCupertinoSheet<void>(
    context: context,
    scrollableBuilder: (_, sc) => _SwaraSheet(firstName: firstName, scroll: sc),
  );
}

class _SwaraSheet extends ConsumerStatefulWidget {
  const _SwaraSheet({required this.firstName, required this.scroll});

  final String firstName;
  final ScrollController scroll;

  @override
  ConsumerState<_SwaraSheet> createState() => _SwaraSheetState();
}

class _SwaraSheetState extends ConsumerState<_SwaraSheet> {
  String? _conversation;

  final _text = TextEditingController();
  final _msgs = <_Msg>[];
  bool _typing = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _ask(String q, _Suggestion? hit) {
    setState(() {
      _msgs.add(_Msg(text: q, me: true));
      _typing = true;
      _text.clear();
    });
    _toEnd();
    if (!ref.read(sampleModeProvider)) {
      _askServer(q);
      return;
    }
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

  Future<void> _askServer(String q) async {
    final api = ref.read(apiClientProvider);
    _Msg reply;
    try {
      _conversation ??= '${(await api.send('POST', '/swara/conversations') as Map)['id']}';
      final r = Map<String, dynamic>.from(await api.send('POST', '/swara/conversations/$_conversation/messages', body: {'text': q}) as Map);
      final acts = r['actions'] as List? ?? const [];
      final a = acts.isEmpty ? null : Map<String, dynamic>.from(acts.first as Map);
      reply = _Msg(text: '${r['text'] ?? ''}', action: a?['label'] as String?, link: a?['deeplink'] as String?, fromServer: true);
    } catch (_) {
      reply = const _Msg(text: 'I couldn’t reach Swara just now. Try again in a moment.');
    }
    if (!mounted) return;
    setState(() {
      _typing = false;
      _msgs.add(reply);
    });
    _toEnd();
  }

  void _toEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.scroll.hasClients) {
        widget.scroll.animateTo(
          widget.scroll.position.maxScrollExtent,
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
    return Material(
      color: kPaper,
      child: Padding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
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
          colors: [kSapphire, kInk],
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: kWhite30,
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
                    Text('Swara', style: ts(size: 18, w: 800, color: _white)),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: kOnline,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(tr('Your family’s health assistant'),
                              overflow: TextOverflow.ellipsis, style: ts(size: 12, w: 400, color: kTeal)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Tap(
                scale: 0.94,
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: kWhite08,
                    border: Border.all(color: kWhite22),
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
      controller: widget.scroll,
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
          Text(tr('TRY ASKING'), style: ts(size: 11, w: 800, color: kSub, ls: 0.12)),
          const SizedBox(height: 10),
          for (final s in _suggestions)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Tap(
                  scale: 0.97,
                  onTap: () => _ask(s.question, s),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 40),
                    padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
                    decoration: BoxDecoration(
                      color: _white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: kSky),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: kTealTint,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Center(child: SmIcon(SmIcons.chipClock, size: 14)),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(tr(s.question), style: ts(size: 13.5, w: 700, color: kSapphire)),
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
                    colors: [Color(0xFF2C5A97), kSapphire],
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
            boxShadow: m.me ? null : const [BoxShadow(color: kInk06, blurRadius: 14, offset: Offset(0, 4))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(m.me || m.fromServer ? text : tr(text), style: ts(size: 14, w: 400, color: m.me ? _white : kInk, lh: m.me ? 1.45 : 1.5)),
              if (m.action != null) ...[
                const SizedBox(height: 10),
                Tap(
                  scale: 0.98,
                  onTap: () {
                    final root = Navigator.of(context, rootNavigator: true).context;
                    Navigator.of(context).pop();
                    go(root, (m.link == null ? null : _linkScreen(m.link!)) ?? _actionScreen(m.action!));
                  },
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.fromLTRB(14, 0, 12, 0),
                    decoration: BoxDecoration(
                      color: kBlueWash,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(m.fromServer ? m.action! : tr(m.action!), style: ts(size: 13, w: 800, color: kSapphire)),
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
        border: Border(top: BorderSide(color: kMist)),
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
                    scrollPadding: kFieldScrollPadding,
                    controller: _text,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    style: ts(size: 14, w: 400, color: kInk),
                    decoration: InputDecoration(
                      hintText: tr('Ask about a medicine, dose or report'),
                      hintStyle: ts(size: 14, w: 400, color: kMuted),
                      filled: true,
                      fillColor: kPaper,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: kSky),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: kSky),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: kSapphire, width: 2),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Tap(
                scale: 0.95,
                onTap: _send,
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: const LinearGradient(
                      begin: Alignment(-0.5, -0.87),
                      end: Alignment(0.5, 0.87),
                      colors: [Color(0xFF2C5A97), kSapphire],
                    ),
                  ),
                  child: const Center(child: SmIcon(SmIcons.send, size: 20)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            tr('Swara can make mistakes. For medical decisions, check with your doctor or pharmacist.'),
            textAlign: TextAlign.center,
            style: ts(size: 11, w: 400, color: kMuted, lh: 1.4),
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
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 1));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started && !reducedMotion(context)) {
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
      label: tr('Swara is typing'),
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
          decoration: const BoxDecoration(shape: BoxShape.circle, color: kMuted),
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

/// The screen for a reply button's deeplink, such as `sarvamed://doses/today`.
String? _linkScreen(String link) {
  final u = Uri.tryParse(link);
  if (u == null) return null;
  return switch (u.host) {
    'doses' => 'DoseTracker',
    'records' || 'analysis' => 'Analysis',
    'cart' => 'RxCart',
    'doctors' || 'consultations' => 'DocList',
    'orders' => 'Orders',
    'labs' => 'LabHome',
    'wallet' => 'Wallet',
    _ => null,
  };
}
