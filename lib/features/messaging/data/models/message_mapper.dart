import '../../../../core/network/api_client.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/message.dart';

abstract final class MessageMapper {
  static Conversation conversation(Json j) => Conversation(
    id: j['id'] as String,
    subject: j['subject'] as String? ?? 'Allô Kickas',
    messages: [for (final m in (j['messages'] as List? ?? const []).cast<Json>()) message(m)],
    pinned: [for (final p in (j['pinned_messages'] as List? ?? const []).cast<Json>()) quote(p)!],
    peerLastReadAt: Fmt.parseDate(j['peer_last_read_at'] as String?),
    myPreviousReadAt: Fmt.parseDate(j['my_previous_read_at'] as String?),
  );

  static Message message(Json j) {
    final item = j['item'] as Json?;
    final order = (j['order'] ?? j['context_order']) as Json?;
    return Message(
      id: j['id'] as String,
      body: j['body'] as String? ?? '',
      fromClient: j['sender_role'] == 'client',
      senderName: j['sender_name'] as String?,
      kind: MessageKind.values.firstWhere((k) => k.name == j['kind'], orElse: () => MessageKind.text),
      item: item == null
          ? null
          : MessageProductCard(
              id: item['id'] as String,
              reference: item['reference'] as String,
              designation: item['designation'] as String,
              thumbnailUrl: item['thumbnail_url'] as String?,
              priceTtc: Fmt.parseAmount(item['price_ttc']),
            ),
      order: order == null ? null : OrderRef(order['id'] as String, order['order_number'] as String),
      photoUrl: j['photo_url'] as String?,
      photoThumbnailUrl: j['photo_thumbnail_url'] as String?,
      createdAt: Fmt.parseDate(j['created_at'] as String?),
      replyTo: quote(j['reply_to'] as Json?),
      pinned: j['pinned'] as bool? ?? false,
      starred: j['starred'] as bool? ?? false,
      deleted: j['deleted'] as bool? ?? false,
      forwarded: j['forwarded'] as bool? ?? false,
      canDelete: j['can_delete'] as bool? ?? false,
      reported: j['reported'] as bool? ?? false,
    );
  }

  static MessageQuote? quote(Json? j) => j == null
      ? null
      : MessageQuote(
          id: j['id'] as String,
          fromClient: j['sender_role'] == 'client',
          senderName: j['sender_name'] as String?,
          body: j['body'] as String? ?? '',
          kind: MessageKind.values.firstWhere((k) => k.name == j['kind'], orElse: () => MessageKind.text),
          photoThumbnailUrl: j['photo_thumbnail_url'] as String?,
          itemDesignation: j['item_designation'] as String?,
        );
}
