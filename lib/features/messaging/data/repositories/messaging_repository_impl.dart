import '../../domain/entities/message.dart';
import '../../domain/repositories/messaging_repository.dart';
import '../datasources/messaging_remote_data_source.dart';
import '../models/message_mapper.dart';

class MessagingRepositoryImpl implements MessagingRepository {
  MessagingRepositoryImpl(this._remote);

  final MessagingRemoteDataSource _remote;

  @override
  Future<Conversation> mine() async => MessageMapper.conversation(await _remote.mine());

  @override
  Future<Conversation> send(
    String conversationId,
    String body, {
    String? itemId,
    String? orderId,
    String? replyToId,
  }) async => MessageMapper.conversation(await _remote.send(conversationId, body, itemId, orderId, replyToId));

  @override
  Future<Conversation> setPinned(String conversationId, String messageId, bool pinned) async =>
      MessageMapper.conversation(await _remote.setPin(conversationId, messageId, pinned));

  @override
  Future<Conversation> setStarred(String conversationId, String messageId, bool starred) async =>
      MessageMapper.conversation(await _remote.setStar(conversationId, messageId, starred));

  @override
  Future<Conversation> report(String conversationId, String messageId, ReportReason reason, {String? comment}) async =>
      MessageMapper.conversation(await _remote.report(conversationId, messageId, reason.name, comment));

  @override
  Future<Conversation> delete(String conversationId, String messageId, {required bool forEveryone}) async =>
      MessageMapper.conversation(await _remote.delete(conversationId, messageId, forEveryone: forEveryone));

  @override
  Future<Conversation> sendPhoto(String conversationId, String filePath, {String? caption, String? replyToId}) async =>
      MessageMapper.conversation(
        await _remote.sendPhoto(conversationId, filePath, caption: caption, replyToId: replyToId),
      );

  @override
  Future<int> unreadCount() async => (await _remote.unread())['unread'] as int? ?? 0;
}
