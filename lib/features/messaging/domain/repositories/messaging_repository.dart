import '../entities/message.dart';

abstract interface class MessagingRepository {
  /// Discussion du client avec le vendeur (l'ouvrir la marque lue).
  Future<Conversation> mine();

  /// `replyToId` : message du même fil auquel on répond (citation).
  Future<Conversation> send(String conversationId, String body, {String? itemId, String? orderId, String? replyToId});
  Future<int> unreadCount();

  /// Photo (carte grise, pièce…) ; `caption` : légende facultative.
  Future<Conversation> sendPhoto(String conversationId, String filePath, {String? caption, String? replyToId});

  /// Épingler / désépingler (visible des deux côtés, 3 au plus).
  Future<Conversation> setPinned(String conversationId, String messageId, bool pinned);

  /// Marquer comme important (personnel).
  Future<Conversation> setStarred(String conversationId, String messageId, bool starred);
  Future<Conversation> report(String conversationId, String messageId, ReportReason reason, {String? comment});

  /// `forEveryone` : son propre message de moins de 48 h ; sinon il disparaît seulement de son écran.
  Future<Conversation> delete(String conversationId, String messageId, {required bool forEveryone});
}
