import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/live_config.dart';
import '../../core/providers.dart';

import '../../core/icons/sm_icon.dart';
import '../data/app_link.dart';
import '../nav.dart';
import '../kit/actions.dart' show call;
import '../kit/kit.dart';
import '../kit/swara.dart';
import '../data/family.dart' show meProvider;
import 'help_live.dart' show shortDay;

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

/// Questions to start with against the server: Swara answers them herself.
const _liveQuestions = [
  'Where is my order?',
  'How do I upload a prescription?',
  'When should I take my medicines?',
];

/// A button under one of Swara's replies.
class _Act {
  const _Act(this.label, {this.type, this.link});

  final String label;
  final String? type;

  /// A `sarvamed://` deeplink, such as `sarvamed://order/{id}`.
  final String? link;
}

class _Msg {
  _Msg({
    required this.text,
    this.me = false,
    this.action,
    this.actions = const [],
    this.id,
    this.emergency = false,
    this.feedback,
    this.fromServer = false,
    this.failed = false,
  });

  /// One message as the server sends it.
  factory _Msg.fromJson(Map<String, dynamic> j) {
    final emergency = j['emergency'] == true || j['handoff'] == 'emergency';
    return _Msg(
      id: j['id'] == null ? null : '${j['id']}',
      text: '${j['text'] ?? ''}',
      me: j['role'] == 'user',
      emergency: emergency,
      feedback: j['feedback'] is String && (j['feedback'] as String).isNotEmpty ? j['feedback'] as String : null,
      fromServer: true,
      actions: [
        for (final a in (j['actions'] as List? ?? const []))
          if (a is Map && '${a['label'] ?? ''}'.isNotEmpty)
            // The emergency card has its own call button.
            if (!(emergency && '${a['type']}'.startsWith('call_emergency')))
              _Act('${a['label']}', type: a['type'] as String?, link: (a['link'] ?? a['deeplink']) as String?),
      ],
    );
  }

  final String text;
  final bool me;

  /// The sample's one canned button.
  final String? action;

  /// The server's buttons.
  final List<_Act> actions;

  /// The server's message id, for thumbs up or down.
  final String? id;

  /// Swara thinks this is an emergency: the reply comes as a red card.
  final bool emergency;

  /// 'up', 'down' or null.
  String? feedback;

  /// Server text is already in the user's language; don't run it through tr().
  final bool fromServer;

  /// The question didn't get an answer (no connection, limit, Swara away).
  final bool failed;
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

  /// The list of past chats is open in place of the chat.
  bool _history = false;
  List<Map<String, dynamic>>? _chats;
  bool _chatsFailed = false;

  /// A button under a reply is working (reordering, looking up an order).
  bool _opening = false;

  bool get _live => !ref.read(sampleModeProvider);

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _ask(String q, _Suggestion? hit) {
    if (_typing) return;
    setState(() {
      _msgs.add(_Msg(text: q, me: true, fromServer: true));
      _typing = true;
      _text.clear();
    });
    _toEnd();
    if (_live) {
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
            : _Msg(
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
      // The reply alone, or {conversationId, question, reply}.
      final m = r['reply'] is Map ? Map<String, dynamic>.from(r['reply'] as Map) : r;
      if (r['conversationId'] is String) _conversation = r['conversationId'] as String;
      reply = _Msg.fromJson(m);
      _chats = null;
    } on ApiException catch (e) {
      reply = _Msg(
        failed: true,
        text: switch ((e.status, e.code)) {
          (429, _) || (_, 'assistant_rate_limited') => 'You’ve reached today’s limit for Swara. You can ask again tomorrow.',
          (503, _) || (_, 'assistant_unavailable') => 'Swara is resting right now. Try again in a little while.',
          _ => 'I couldn’t reach Swara just now. Try again in a moment.',
        },
      );
    } catch (_) {
      reply = _Msg(failed: true, text: 'I couldn’t reach Swara just now. Try again in a moment.');
    }
    if (!mounted) return;
    setState(() {
      _typing = false;
      _msgs.add(reply);
    });
    _toEnd();
  }

  Future<void> _feedback(_Msg m, bool helpful) async {
    final id = m.id;
    if (id == null) return;
    final value = helpful ? 'up' : 'down';
    if (m.feedback == value) return;
    HapticFeedback.selectionClick();
    final was = m.feedback;
    setState(() => m.feedback = value);
    try {
      await ref.read(apiClientProvider).send('POST', '/swara/messages/$id/feedback', body: {'helpful': helpful});
    } catch (e) {
      if (!mounted) return;
      setState(() => m.feedback = was);
      toast(context, friendlyError(e));
    }
  }

  /// Opens what a reply's button points at, closing the sheet first.
  Future<void> _open(_Act a) async {
    if (_opening) return;
    HapticFeedback.selectionClick();
    setState(() => _opening = true);
    final screen = await resolveAppLink(context, ref, link: a.link, type: a.type);
    if (!mounted) return;
    setState(() => _opening = false);
    if (screen == null) return;
    final root = Navigator.of(context, rootNavigator: true).context;
    Navigator.of(context).pop();
    go(root, screen);
  }

  Future<void> _loadChats() async {
    setState(() => _chatsFailed = false);
    try {
      final r = await ref.read(apiClientProvider).send('GET', '/swara/conversations');
      final rows = r is List ? r : (r is Map ? (r['items'] ?? r['data']) as List? ?? const [] : const []);
      if (!mounted) return;
      setState(() => _chats = [for (final c in rows) if (c is Map) Map<String, dynamic>.from(c)]);
    } catch (_) {
      if (mounted) setState(() => _chatsFailed = true);
    }
  }

  void _showHistory() {
    HapticFeedback.selectionClick();
    setState(() => _history = true);
    _loadChats();
  }

  void _newChat() {
    HapticFeedback.selectionClick();
    _timer?.cancel();
    setState(() {
      _history = false;
      _conversation = null;
      _msgs.clear();
      _typing = false;
    });
  }

  Future<void> _openChat(String id) async {
    setState(() {
      _history = false;
      _conversation = id;
      _msgs.clear();
      _typing = true;
    });
    try {
      final r = await ref.read(apiClientProvider).send('GET', '/swara/conversations/$id/messages');
      final rows = r is List ? r : (r is Map ? (r['items'] ?? r['messages'] ?? r['data']) as List? ?? const [] : const []);
      if (!mounted || _conversation != id) return;
      setState(() {
        _typing = false;
        _msgs.addAll([for (final m in rows) if (m is Map) _Msg.fromJson(Map<String, dynamic>.from(m))]);
      });
      _toEnd();
    } catch (_) {
      if (!mounted || _conversation != id) return;
      setState(() {
        _typing = false;
        _msgs.add(_Msg(failed: true, text: 'Couldn’t open this chat. Try again.'));
      });
    }
  }

  Future<void> _deleteChat(String id) async {
    if (!await confirm(context, 'Delete this chat?', 'It’s removed from your chats with Swara.', ok: 'Delete', destructive: true)) return;
    if (!mounted) return;
    final before = _chats;
    setState(() => _chats = [for (final c in _chats ?? const <Map<String, dynamic>>[]) if ('${c['id']}' != id) c]);
    try {
      await ref.read(apiClientProvider).send('DELETE', '/swara/conversations/$id');
      if (_conversation == id && mounted) {
        setState(() {
          _conversation = null;
          _msgs.clear();
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _chats = before);
      toast(context, friendlyError(e));
    }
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
              if (!ref.watch(sampleModeProvider)) ...[
                if (!_history) ...[
                  _round('Your chats', _showHistory, const Icon(CupertinoIcons.clock, size: 18, color: _white)),
                  const SizedBox(width: 8),
                ],
                if (_history || _msgs.isNotEmpty) ...[
                  _round('New chat', _newChat, const Icon(CupertinoIcons.square_pencil, size: 18, color: _white)),
                  const SizedBox(width: 8),
                ],
              ],
              _round('Close', () => Navigator.of(context).pop(), const SmIcon(SmIcons.close, size: 18)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _round(String label, VoidCallback onTap, Widget icon) => Semantics(
        button: true,
        label: tr(label),
        child: Tap(
          scale: 0.94,
          onTap: onTap,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: kWhite08,
              border: Border.all(color: kWhite22),
            ),
            child: Center(child: icon),
          ),
        ),
      );

  Widget _body() {
    if (_history) return _chatList();
    final empty = _msgs.isEmpty && !_typing;
    final live = !ref.watch(sampleModeProvider);
    final name = live ? (ref.watch(meProvider).valueOrNull?.name ?? '').split(' ').first : widget.firstName;
    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      children: [
        _bubble(
          _Msg(
            text: name.isEmpty
                ? 'Hi! I can help with medicines, dose reminders and reports for everyone in your family. What would you like to know?'
                : 'Hi {name}! I can help with medicines, dose reminders and reports for '
                    'everyone in your family. What would you like to know?',
          ),
          name: name,
        ),
        for (final m in _msgs) ...[
          const SizedBox(height: 10),
          m.emergency ? _emergency(m) : _bubble(m),
        ],
        if (_typing) ...[
          const SizedBox(height: 10),
          const Align(alignment: Alignment.centerLeft, child: _TypingDots()),
        ],
        if (empty) ...[
          const SizedBox(height: 16),
          Text(tr('TRY ASKING'), style: ts(size: 11, w: 800, color: kSub, ls: 0.12)),
          const SizedBox(height: 10),
          // Against the server these are only questions: Swara answers them.
          for (final (q, hit) in <(String, _Suggestion?)>[
            if (live) for (final q in _liveQuestions) (q, null) else for (final s in _suggestions) (s.question, s),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Tap(
                  scale: 0.97,
                  onTap: () => _ask(tr(q), hit),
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
                          child: Text(tr(q), style: ts(size: 13.5, w: 700, color: kSapphire)),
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

  /// Past chats with Swara: open one, or delete it.
  Widget _chatList() {
    final chats = _chats;
    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      children: [
        Text(tr('YOUR CHATS'), style: ts(size: 11, w: 800, color: kSub, ls: 0.12)),
        const SizedBox(height: 10),
        if (chats == null && !_chatsFailed)
          const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: CupertinoActivityIndicator()))
        else if (chats == null)
          Padding(
            padding: const EdgeInsets.only(top: 30),
            child: Column(children: [
              Text(tr('Couldn’t load your chats'), textAlign: TextAlign.center, style: ts(size: 14, w: 700, color: kInk)),
              const SizedBox(height: 10),
              Tap(scale: 0.97, onTap: _loadChats, child: Text(tr('Try again'), style: ts(size: 14, w: 800, color: kSapphire))),
            ]),
          )
        else if (chats.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 30),
            child: Text(tr('No chats yet. Ask Swara anything to start one.'),
                textAlign: TextAlign.center, style: ts(size: 14, w: 400, color: kSub, lh: 1.45)),
          )
        else
          for (final c in chats) _chatRow(c),
      ],
    );
  }

  Widget _chatRow(Map<String, dynamic> c) {
    final id = '${c['id']}';
    final title = '${c['title'] ?? ''}'.trim();
    final at = DateTime.tryParse('${c['lastMessageAt'] ?? c['updatedAt'] ?? c['createdAt'] ?? ''}')?.toLocal();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Tap(
        scale: 0.98,
        onTap: () => _openChat(id),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          decoration: BoxDecoration(
            color: _white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: kSky),
          ),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title.isEmpty ? tr('Chat with Swara') : title,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(size: 14, w: 700, color: kInk)),
                if (at != null) ...[
                  const SizedBox(height: 2),
                  Text(shortDay(at), style: ts(size: 12, w: 400, color: kMuted)),
                ],
              ]),
            ),
            Semantics(
              button: true,
              label: tr('Delete'),
              child: Tap(
                scale: 0.9,
                onTap: () => _deleteChat(id),
                child: const SizedBox(width: 40, height: 40, child: Center(child: Icon(CupertinoIcons.trash, size: 18, color: kMuted))),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  /// An answer Swara thinks is an emergency: red, with the ambulance number.
  Widget _emergency(_Msg m) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kRedTint,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kRed, width: 1.5),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          const Icon(CupertinoIcons.exclamationmark_triangle_fill, size: 18, color: kRed),
          const SizedBox(width: 8),
          Expanded(child: Text(tr('This may be an emergency'), style: ts(size: 15, w: 800, color: kRed))),
        ]),
        const SizedBox(height: 8),
        Text(m.text, style: ts(size: 14, w: 400, color: kInk, lh: 1.5)),
        const SizedBox(height: 12),
        Tap(
          scale: 0.98,
          onTap: () => call('108'),
          child: Container(
            height: 48,
            decoration: BoxDecoration(color: kRed, borderRadius: BorderRadius.circular(14)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(CupertinoIcons.phone_fill, size: 18, color: _white),
              const SizedBox(width: 8),
              Text(tr('Call 108'), style: ts(size: 15, w: 800, color: _white)),
            ]),
          ),
        ),
        for (final a in m.actions) ...[const SizedBox(height: 8), _actionButton(a.label, () => _open(a), fromServer: true)],
      ]),
    );
  }

  Widget _actionButton(String label, VoidCallback onTap, {required bool fromServer}) => Tap(
        scale: 0.98,
        onTap: onTap,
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
                child: Text(fromServer ? label : tr(label), style: ts(size: 13, w: 800, color: kSapphire)),
              ),
              _opening && fromServer ? const CupertinoActivityIndicator(radius: 8) : const SmIcon(SmIcons.sheetArrow, size: 16),
            ],
          ),
        ),
      );

  Widget _thumb(_Msg m, bool up) {
    final on = m.feedback == (up ? 'up' : 'down');
    return Semantics(
      button: true,
      selected: on,
      label: tr(up ? 'Helpful' : 'Not helpful'),
      child: Tap(
        scale: 0.9,
        onTap: () => _feedback(m, up),
        child: SizedBox(
          width: 34,
          height: 30,
          child: Center(
            child: Icon(
              up
                  ? (on ? CupertinoIcons.hand_thumbsup_fill : CupertinoIcons.hand_thumbsup)
                  : (on ? CupertinoIcons.hand_thumbsdown_fill : CupertinoIcons.hand_thumbsdown),
              size: 17,
              color: on ? kSapphire : kMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _bubble(_Msg m, {String? name}) {
    final maxW = MediaQuery.sizeOf(context).width * (m.me ? 0.8 : 0.84);
    final text = name == null ? m.text : m.text.replaceAll('{name}', name);
    final bubble = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: m.me ? null : (m.failed ? kAmberSoft : _white),
        gradient: m.me
            ? const LinearGradient(
                begin: Alignment(-0.5, -0.87),
                end: Alignment(0.5, 0.87),
                colors: [Color(0xFF2C5A97), kSapphire],
              )
            : null,
        border: m.failed ? Border.all(color: kAmberLine) : null,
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
        boxShadow: m.me || m.failed ? null : const [BoxShadow(color: kInk06, blurRadius: 14, offset: Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(m.me || m.fromServer ? text : tr(text), style: ts(size: 14, w: 400, color: m.me ? _white : kInk, lh: m.me ? 1.45 : 1.5)),
          if (m.action != null) ...[
            const SizedBox(height: 10),
            _actionButton(m.action!, () {
              final root = Navigator.of(context, rootNavigator: true).context;
              Navigator.of(context).pop();
              go(root, _actionScreen(m.action!));
            }, fromServer: false),
          ],
          for (final a in m.actions) ...[
            const SizedBox(height: 8),
            _actionButton(a.label, () => _open(a), fromServer: true),
          ],
        ],
      ),
    );
    return Align(
      alignment: m.me ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxW),
        child: !m.me && m.id != null
            ? Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                bubble,
                Padding(
                  padding: const EdgeInsets.only(top: 2, left: 4),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [_thumb(m, true), _thumb(m, false)]),
                ),
              ])
            : bubble,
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
      return 'Search';
  }
}
