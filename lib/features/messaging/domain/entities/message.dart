import 'package:equatable/equatable.dart';

enum MessageKind { text, invoice, offer, photo, deleted }

/// Motifs de signalement (mêmes valeurs que l'API).
enum ReportReason {
  inappropriate('Contenu inapproprié'),
  scam('Arnaque ou fraude'),
  harassment('Harcèlement ou insultes'),
  spam('Spam'),
  other('Autre');

  const ReportReason(this.label);
  final String label;
}

class MessageProductCard extends Equatable {
  const MessageProductCard({
    required this.id,
    required this.reference,
    required this.designation,
    this.thumbnailUrl,
    this.priceTtc,
  });

  final String id;
  final String reference;
  final String designation;
  final String? thumbnailUrl;
  final num? priceTtc;

  @override
  List<Object?> get props => [id];
}

class OrderRef extends Equatable {
  const OrderRef(this.id, this.orderNumber);

  final String id;
  final String orderNumber;

  @override
  List<Object?> get props => [id];
}

/// Aperçu du message auquel on répond (citation au-dessus de la réponse, comme sur WhatsApp).
class MessageQuote extends Equatable {
  const MessageQuote({
    required this.id,
    required this.fromClient,
    required this.body,
    this.senderName,
    this.kind = MessageKind.text,
    this.photoThumbnailUrl,
    this.itemDesignation,
  });

  /// Citation d'un message déjà affiché (réponse en cours de saisie, affichage optimiste).
  factory MessageQuote.of(Message m) => MessageQuote(
    id: m.id,
    fromClient: m.fromClient,
    body: m.body,
    senderName: m.senderName,
    kind: m.kind,
    photoThumbnailUrl: m.photoThumbnailUrl,
    itemDesignation: m.item?.designation,
  );

  final String id;
  final bool fromClient;
  final String body;
  final String? senderName;
  final MessageKind kind;
  final String? photoThumbnailUrl;
  final String? itemDesignation;

  /// Texte court à afficher dans la citation.
  String get preview {
    final text = body.trim();
    if (kind == MessageKind.deleted) return 'Message supprimé';
    if (kind == MessageKind.photo && (text.isEmpty || text == '📷 Photo')) return '📷 Photo';
    if (text.isEmpty && itemDesignation != null) return itemDesignation!;
    return text;
  }

  @override
  List<Object?> get props => [id];
}

class Message extends Equatable {
  const Message({
    required this.id,
    required this.body,
    required this.fromClient,
    this.senderName,
    this.kind = MessageKind.text,
    this.item,
    this.order,
    this.photoUrl,
    this.photoThumbnailUrl,
    this.createdAt,
    this.replyTo,
    this.pinned = false,
    this.starred = false,
    this.deleted = false,
    this.forwarded = false,
    this.canDelete = false,
    this.reported = false,
    this.localPhotoPath,
    this.pending = false,
  });

  final String id;
  final String body;

  /// Message écrit par le client (bulle à droite).
  final bool fromClient;
  final String? senderName;
  final MessageKind kind;
  final MessageProductCard? item;

  /// Offre ou commande liée au message.
  final OrderRef? order;
  final String? photoUrl;
  final String? photoThumbnailUrl;
  final DateTime? createdAt;

  /// Message auquel celui-ci répond.
  final MessageQuote? replyTo;

  /// Épinglé en haut de la discussion (visible des deux côtés).
  final bool pinned;

  /// Marqué important par le client (personnel).
  final bool starred;

  /// Supprimé pour tous : contenu masqué.
  final bool deleted;
  final bool forwarded;

  /// Le client peut le supprimer pour tous (son message, texte ou photo, de moins de 48 h).
  final bool canDelete;

  /// Signalé par le client.
  final bool reported;

  /// Photo en cours d'envoi (fichier du téléphone, affichage optimiste).
  final String? localPhotoPath;

  /// Texte utile du message (pour copier, transférer, citer).
  String get plainText {
    final t = body.trim();
    if (kind == MessageKind.photo && (t.isEmpty || t == '📷 Photo')) return '';
    return t.isEmpty ? (item?.designation ?? '') : t;
  }

  /// Envoi en cours (affichage optimiste).
  final bool pending;

  @override
  List<Object?> get props => [id, body, pending, pinned, starred, deleted, reported];
}

class Conversation extends Equatable {
  const Conversation({
    required this.id,
    required this.subject,
    this.messages = const [],
    this.pinned = const [],
    this.peerLastReadAt,
    this.myPreviousReadAt,
  });

  final String id;
  final String subject;
  final List<Message> messages;

  /// Messages épinglés, le plus récent d'abord.
  final List<MessageQuote> pinned;

  /// Dernière lecture par le vendeur : ✓✓ bleus sur les messages du client envoyés avant.
  final DateTime? peerLastReadAt;

  /// Dernière lecture par le client avant cette ouverture : séparateur « messages non lus ».
  final DateTime? myPreviousReadAt;

  /// Message du client lu par le vendeur.
  bool isRead(Message m) => peerLastReadAt != null && m.createdAt != null && !m.createdAt!.isAfter(peerLastReadAt!);

  Conversation withMessages(List<Message> messages) => Conversation(
    id: id,
    subject: subject,
    messages: messages,
    pinned: pinned,
    peerLastReadAt: peerLastReadAt,
    myPreviousReadAt: myPreviousReadAt,
  );

  @override
  List<Object?> get props => [id, messages, pinned, peerLastReadAt];
}
