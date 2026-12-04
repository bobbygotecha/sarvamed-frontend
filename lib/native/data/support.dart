import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';

/// A help topic with its articles (`GET /support/topics`).
class HelpTopic {
  const HelpTopic({required this.id, required this.title, required this.articles});
  final String id;
  final String title;
  final List<HelpArticle> articles;

  factory HelpTopic.fromJson(Map<String, dynamic> j) => HelpTopic(
        id: '${j['id']}',
        title: '${j['title'] ?? ''}',
        articles: [
          for (final a in (j['articles'] as List? ?? const []))
            if (a is Map) HelpArticle(title: '${a['title'] ?? ''}', body: '${a['body'] ?? ''}', topicId: '${j['id']}'),
        ],
      );
}

class HelpArticle {
  const HelpArticle({required this.title, required this.body, required this.topicId});
  final String title;
  final String body;
  final String topicId;
}

final helpTopicsProvider = FutureProvider.autoDispose<List<HelpTopic>>((ref) async {
  final rows = await ref.watch(apiClientProvider).getItems('/support/topics');
  return [for (final r in rows) HelpTopic.fromJson(r)];
});

/// One message in a support request.
class TicketMessage {
  const TicketMessage({required this.fromUs, required this.text, this.at});
  final bool fromUs; // true when the customer wrote it
  final String text;
  final DateTime? at;
}

/// A support request (`/support/tickets`).
class Ticket {
  const Ticket(
      {required this.id, required this.topic, required this.status, this.subject, this.updatedAt, this.messages = const []});
  final String id;
  final String topic;
  final String status; // open | awaiting_customer | resolved (or closed)
  final String? subject;
  final DateTime? updatedAt;
  final List<TicketMessage> messages;

  bool get closed => status == 'resolved' || status == 'closed';

  factory Ticket.fromJson(Map<String, dynamic> j) => Ticket(
        id: '${j['id']}',
        topic: '${j['topic'] ?? j['category'] ?? 'other'}',
        status: '${j['status'] ?? 'open'}',
        subject: j['subject'] as String?,
        updatedAt: DateTime.tryParse('${j['updatedAt'] ?? j['createdAt']}')?.toLocal(),
        messages: [
          for (final m in (j['messages'] as List? ?? const []))
            if (m is Map)
              TicketMessage(
                fromUs: '${m['from'] ?? m['sender']}' == 'customer',
                text: '${m['text'] ?? m['message'] ?? ''}',
                at: DateTime.tryParse('${m['createdAt']}')?.toLocal(),
              ),
        ],
      );
}

final ticketsProvider = FutureProvider.autoDispose<List<Ticket>>((ref) async {
  final rows = await ref.watch(apiClientProvider).getItems('/support/tickets');
  return [for (final r in rows) Ticket.fromJson(r)];
});

final ticketProvider = FutureProvider.autoDispose.family<Ticket, String>(
    (ref, id) async => Ticket.fromJson(await ref.watch(apiClientProvider).getMap('/support/tickets/$id')));

/// The topic's name for a request ("order" → "Orders and delivery").
String ticketTopicName(String topic) => switch (topic) {
      'order' || 'orders' => 'Orders and delivery',
      'payment' || 'payments' => 'Payments and refunds',
      'consultation' || 'consultations' => 'Doctor consults',
      'lab' || 'labs' => 'Lab tests',
      'account' => 'Family and account',
      _ => 'Something else',
    };
