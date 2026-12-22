import 'package:dio/dio.dart';

import '../../../../core/network/api_client.dart';

class MessagingRemoteDataSource {
  MessagingRemoteDataSource(this._api);

  final ApiClient _api;

  Future<Json> mine() => _api.get<Json>('/shop/conversations/mine');

  Future<Json> send(String id, String body, String? itemId, String? orderId, String? replyToId) => _api.post<Json>(
    '/shop/conversations/$id/messages',
    data: {'body': body, 'item_id': itemId, 'order_id': orderId, 'reply_to_id': replyToId},
  );

  Future<Json> setPin(String id, String messageId, bool on) => on
      ? _api.put<Json>('/shop/conversations/$id/messages/$messageId/pin')
      : _api.delete<Json>('/shop/conversations/$id/messages/$messageId/pin');

  Future<Json> setStar(String id, String messageId, bool on) => on
      ? _api.put<Json>('/shop/conversations/$id/messages/$messageId/star')
      : _api.delete<Json>('/shop/conversations/$id/messages/$messageId/star');

  Future<Json> report(String id, String messageId, String reason, String? comment) => _api.post<Json>(
    '/shop/conversations/$id/messages/$messageId/report',
    data: {'reason': reason, 'comment': comment},
  );

  Future<Json> delete(String id, String messageId, {required bool forEveryone}) => _api.delete<Json>(
    '/shop/conversations/$id/messages/$messageId',
    query: {'scope': forEveryone ? 'everyone' : 'me'},
  );

  Future<Json> sendPhoto(String id, String filePath, {String? caption, String? replyToId}) async => _api.post<Json>(
    '/shop/conversations/$id/photo',
    data: FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath, filename: 'photo.jpg'),
      if (caption != null && caption.isNotEmpty) 'body': caption,
      'reply_to_id': ?replyToId,
    }),
  );

  Future<Json> unread() => _api.get<Json>('/shop/conversations/unread-count');
}
