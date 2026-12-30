import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/live_config.dart';
import '../../core/providers.dart';
import '../data/family.dart';
import '../data/order.dart' show orderScreen;
import '../data/orders.dart';
import '../data/session.dart';
import '../data/support.dart';
import '../kit/kit.dart';
import '../nav.dart';
import 'swara_sheet.dart';

/// Help and support on the live server: the server's help articles, the
/// person's support requests, and a way to write a new one.
class HelpLive extends ConsumerStatefulWidget {
  const HelpLive({super.key});

  @override
  ConsumerState<HelpLive> createState() => _HelpLiveState();
}

class _HelpLiveState extends ConsumerState<HelpLive> {
  final _q = TextEditingController();
  String? _topic;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  static String _icon(String id) => switch (id) {
        'orders' || 'order' => 'k4d7b0e',
        'payments' || 'payment' => 'kd26d86',
        'prescriptions' => 'kf6efbc',
        _ => 'k30df1d',
      };

  @override
  Widget build(BuildContext context) {
    final topics = ref.watch(helpTopicsProvider);
    final tickets = ref.watch(ticketsProvider).valueOrNull ?? const <Ticket>[];
    final orders = ref.watch(ordersProvider).valueOrNull;
    final recent = orders?.active ?? orders?.past.firstOrNull;
    final first = ref.watch(meProvider).valueOrNull?.name.split(' ').first ?? '';
    final all = [for (final t in topics.valueOrNull ?? const <HelpTopic>[]) ...t.articles];
    final q = _q.text.trim().toLowerCase();
    final hits = q.isEmpty
        ? (_topic == null ? const <HelpArticle>[] : all.where((a) => a.topicId == _topic).toList())
        : all.where((a) => a.title.toLowerCase().contains(q) || a.body.toLowerCase().contains(q)).toList();
    final showHits = q.isNotEmpty || _topic != null;
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: NScreen(
        headerHeight: 84,
        header: const TopBar(title: 'Help and support', titleSize: 19, sub: 'Every day, 8 AM to 10 PM'),
        onRefresh: () async {
          ref.invalidate(helpTopicsProvider);
          ref.invalidate(ticketsProvider);
          await ref.read(ticketsProvider.future).catchError((_) => const <Ticket>[]);
        },
        slivers: [
          box(
            VStack(gap: 18, [
              LiquidGlass(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(children: [
                  const Sv('k058f30', size: 19, color: kSub),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Material(
                      type: MaterialType.transparency,
                      child: TextField(
                        scrollPadding: kFieldScrollPadding,
                        controller: _q,
                        onChanged: (_) => setState(() => _topic = null),
                        textInputAction: TextInputAction.search,
                        cursorColor: kSapphire,
                        style: ts(size: 15),
                        decoration: InputDecoration.collapsed(hintText: tr('Search help articles'), hintStyle: ts(size: 15, color: kMuted)),
                      ),
                    ),
                  ),
                  if (showHits)
                    Tap(
                      label: 'Clear search',
                      onTap: () => setState(() {
                        _q.clear();
                        _topic = null;
                      }),
                      child: const MinTap(child: Sv('k983d2c', size: 16, color: kMuted)),
                    ),
                ]),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                child: !showHits
                    ? const SizedBox(width: double.infinity)
                    : NGroup(inset: 16, [
                        if (hits.isEmpty) const NRow(title: 'No articles match', sub: 'Try another word, or write to us below'),
                        for (final h in hits) NRow(title: h.title, chevron: true, onTap: () => _article(context, h)),
                      ]),
              ),
              if (recent != null)
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Padding(padding: EdgeInsets.only(bottom: 10), child: Label('YOUR RECENT ORDER')),
                  Card2(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(12)),
                          child: const Center(child: Sv('k10f0a7', size: 24)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            T('#${recent.id.length > 10 ? recent.id.substring(0, 8).toUpperCase() : recent.id}', size: 15, w: 700),
                            T('${recent.line} · ${recent.total}', size: 13, color: kSub, ellipsis: true),
                          ]),
                        ),
                      ]),
                      const SizedBox(height: 12),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        if (orderStage(recent.status) == 'In progress')
                          _chip('Where is my order?', () {
                            lastOrderId = recent.id;
                            go(context, orderScreen(recent.status));
                          }),
                        _chip('Get help with this order', () => writeToSupport(context, ref, topic: 'order', orderId: recent.id)),
                      ]),
                    ]),
                  ),
                ]),
              if (tickets.isNotEmpty)
                NGroup(title: 'YOUR REQUESTS', [
                  for (final t in tickets.take(5))
                    NRow(
                      leading: IconTile(_icon(t.topic), tone: t.closed ? Tone.green : Tone.blue),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      title: t.subject ?? ticketTopicName(t.topic),
                      sub: '${t.closed ? tr('Resolved') : (t.status == 'awaiting_customer' ? tr('Waiting for your reply') : tr('In progress'))}'
                          '${t.updatedAt == null ? '' : ' · ${shortDay(t.updatedAt!)}'}',
                      chevron: true,
                      onTap: () => showTicket(context, t.id),
                    ),
                ]),
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Padding(padding: EdgeInsets.only(bottom: 10), child: Label('BROWSE TOPICS')),
                if (topics.hasError && !topics.hasValue)
                  LoadError(topics.error, onRetry: () => ref.invalidate(helpTopicsProvider))
                else if (!topics.hasValue)
                  const SkeletonCard(lines: 3)
                else
                  NGroup([
                    for (final t in topics.requireValue)
                      NRow(
                        leading: IconTile(_icon(t.id)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        title: t.title,
                        sub: t.articles.length == 1 ? tr('1 article') : '${t.articles.length} ${tr('articles')}',
                        chevron: true,
                        onTap: () => setState(() {
                          _q.clear();
                          _topic = _topic == t.id ? null : t.id;
                        }),
                      ),
                  ]),
              ]),
              Row(children: [
                Expanded(
                    child: PrimaryButton('Write to us',
                        icon: const Sv('ked6f7b', size: 18, color: Colors.white), onTap: () => writeToSupport(context, ref))),
                if (ref.watch(liveConfigProvider).on(Feature.swara)) ...[
                const SizedBox(width: 10),
                Expanded(
                    child: SecondaryButton('Ask Swara',
                        icon: const Sv('k058f30', size: 18, color: kSapphire),
                        onTap: () => showSwaraSheet(context, firstName: first))),
                ],
              ]),
            ]),
            t: 4,
            b: 20,
          ),
        ],
      ),
    );
  }

  Widget _chip(String t, VoidCallback onTap) => Tap(
        scale: 0.95,
        onTap: onTap,
        child: LiquidGlass(
            height: 34,
            radius: 999,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(mainAxisSize: MainAxisSize.min, children: [T(t, size: 13, w: 700, color: kInk2)])),
      );

  void _article(BuildContext context, HelpArticle a) => showNSheet<void>(
        context,
        (c) => Padding(
          padding: sheetPad(c, top: 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            T(a.title, size: 20, w: 800, lh: 1.25),
            const SizedBox(height: 10),
            T(a.body, size: 15, lh: 1.55, color: kBody),
            const SizedBox(height: 22),
            SecondaryButton('Still need help? Write to us', onTap: () {
              Navigator.of(c).pop();
              writeToSupport(context, ref, topic: a.topicId);
            }),
            const SizedBox(height: 8),
          ]),
        ),
      );
}

/// "4 Dec" for a date.
String shortDay(DateTime d) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${tr(m[d.month - 1])}';
}

const _topics = [
  ('order', 'Orders and delivery'),
  ('payment', 'Payments and refunds'),
  ('consultation', 'Doctor consults'),
  ('lab', 'Lab tests'),
  ('account', 'Family and account'),
  ('other', 'Something else'),
];

/// Opens a new support request: pick a topic, describe the problem, send.
Future<void> writeToSupport(BuildContext context, WidgetRef ref, {String? topic, String? orderId}) async {
  var picked = _topics.where((t) => topic != null && topic.startsWith(t.$1)).firstOrNull?.$1 ?? 'other';
  final text = TextEditingController();
  var sending = false;
  final id = await showAppSheet<String>(
    context,
    title: 'Write to us',
    subtitle: orderId == null ? 'We usually reply within a few hours' : 'About order #${orderId.length > 10 ? orderId.substring(0, 8).toUpperCase() : orderId}',
    color: Colors.white,
    builder: (c, sc) => StatefulBuilder(
      builder: (c, set) => SingleChildScrollView(
        controller: sc,
        padding: sheetPad(c, top: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Label('TOPIC'),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in _topics)
              if ((t.$1 != 'consultation' || liveConfigOf(context).on(Feature.doctorConsults)) &&
                  (t.$1 != 'lab' || liveConfigOf(context).on(Feature.labTests)))
                Choice(t.$2, selected: picked == t.$1, onTap: () => set(() => picked = t.$1)),
          ]),
          const SizedBox(height: 18),
          const Label('WHAT HAPPENED?'),
          const SizedBox(height: 8),
          CupertinoTextField(
            scrollPadding: kFieldScrollPadding,
            controller: text,
            minLines: 4,
            maxLines: 8,
            maxLength: 1000,
            placeholder: tr('Tell us in a few words'),
            onChanged: (_) => set(() {}),
            padding: const EdgeInsets.all(14),
            style: ts(size: 16),
            decoration: BoxDecoration(color: kField, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBorderStrong)),
          ),
          const SizedBox(height: 18),
          PrimaryButton('Send', enabled: text.text.trim().length >= 3, loading: sending, onTap: () async {
            set(() => sending = true);
            try {
              final r = await ref.read(apiClientProvider).send('POST', '/support/tickets', body: {
                'topic': picked,
                'message': text.text.trim(),
                if (orderId != null) 'orderPublicId': orderId,
              });
              ref.invalidate(ticketsProvider);
              HapticFeedback.mediumImpact();
              if (c.mounted) Navigator.of(c).pop('${(r as Map)['id']}');
            } catch (e) {
              set(() => sending = false);
              if (c.mounted) toast(c, friendlyError(e));
            }
          }),
          const SizedBox(height: 8),
        ]),
      ),
    ),
  );
  if (id != null && context.mounted) {
    toast(context, 'Sent. We’ll reply here and notify you');
    await showTicket(context, id);
  }
}

/// A support request's conversation, with a box to reply.
Future<void> showTicket(BuildContext context, String id) => showAppSheet<void>(
      context,
      title: 'Your request',
      color: Colors.white,
      full: true,
      builder: (c, sc) => _TicketThread(id: id, controller: sc),
    );

class _TicketThread extends ConsumerStatefulWidget {
  const _TicketThread({required this.id, required this.controller});
  final String id;
  final ScrollController controller;

  @override
  ConsumerState<_TicketThread> createState() => _TicketThreadState();
}

class _TicketThreadState extends ConsumerState<_TicketThread> {
  final _text = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = _text.text.trim();
    if (t.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await ref.read(apiClientProvider).send('POST', '/support/tickets/${widget.id}/messages', body: {'text': t});
      _text.clear();
      ref.invalidate(ticketProvider(widget.id));
      ref.invalidate(ticketsProvider);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(ticketProvider(widget.id));
    final tk = t.valueOrNull;
    return Column(children: [
      Expanded(
        child: ListView(controller: widget.controller, padding: sheetPad(context, top: 4), children: [
          if (t.hasError && tk == null) LoadError(t.error, onRetry: () => ref.invalidate(ticketProvider(widget.id))),
          if (tk == null && !t.hasError) const SkeletonCard(lines: 3),
          if (tk != null) ...[
            Row(children: [
              Expanded(child: T(tk.subject ?? ticketTopicName(tk.topic), size: 17, w: 800, ellipsis: true)),
              Pill(tk.closed ? 'Resolved' : 'In progress', bg: tk.closed ? kGreenTint : kBlueTint, fg: tk.closed ? kGreen : kSapphire, w: 800),
            ]),
            const SizedBox(height: 4),
            T(ticketTopicName(tk.topic), size: 13, color: kSub),
            const SizedBox(height: 14),
            for (final m in tk.messages)
              Align(
                alignment: m.fromUs ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  constraints: const BoxConstraints(maxWidth: 300),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: m.fromUs ? kSapphire : kBg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T(m.text, size: 15, lh: 1.4, color: m.fromUs ? Colors.white : kInk),
                    if (m.at != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: T('${shortDay(m.at!)}, ${m.at!.hour.toString().padLeft(2, '0')}:${m.at!.minute.toString().padLeft(2, '0')}',
                            size: 11, color: m.fromUs ? kWhite70 : kSub),
                      ),
                  ]),
                ),
              ),
            if (!tk.messages.any((m) => !m.fromUs))
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: T('Our team will reply here. We’ll also send you a notification.', size: 13, lh: 1.45, color: kSub),
              ),
          ],
        ]),
      ),
      if (tk != null && !tk.closed)
        Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom),
          child: Row(children: [
            Expanded(
              child: CupertinoTextField(
                controller: _text,
                minLines: 1,
                maxLines: 4,
                placeholder: tr('Write a reply'),
                onChanged: (_) => setState(() {}),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                style: ts(size: 15),
                decoration: BoxDecoration(color: kField, borderRadius: BorderRadius.circular(20), border: Border.all(color: kBorderStrong)),
              ),
            ),
            const SizedBox(width: 8),
            Tap(
              scale: 0.9,
              label: 'Send',
              onTap: _text.text.trim().isEmpty ? null : _send,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: _text.text.trim().isEmpty ? kBorderStrong : kSapphire, shape: BoxShape.circle),
                child: Center(
                    child: _sending
                        ? const CupertinoActivityIndicator(color: Colors.white)
                        : const Icon(Icons.arrow_upward_rounded, size: 22, color: Colors.white)),
              ),
            ),
          ]),
        ),
    ]);
  }
}
