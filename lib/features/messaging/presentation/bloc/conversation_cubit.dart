import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/bloc/load_status.dart';
import '../../../../core/error/app_exception.dart';
import '../../domain/entities/message.dart';
import '../../domain/repositories/messaging_repository.dart';

class ConversationState extends Equatable {
  const ConversationState({
    this.status = LoadStatus.initial,
    this.conversation,
    this.sending = false,
    this.error,
    this.replyingTo,
  });

  final LoadStatus status;
  final Conversation? conversation;
  final bool sending;
  final String? error;

  /// Message auquel le prochain envoi répondra (bandeau au-dessus de la zone de saisie).
  final Message? replyingTo;

  List<Message> get messages => conversation?.messages ?? const [];

  ConversationState copyWith({
    LoadStatus? status,
    Conversation? conversation,
    bool? sending,
    String? error,
    Message? Function()? replyingTo,
  }) => ConversationState(
    status: status ?? this.status,
    conversation: conversation ?? this.conversation,
    sending: sending ?? this.sending,
    error: error,
    replyingTo: replyingTo == null ? this.replyingTo : replyingTo(),
  );

  @override
  List<Object?> get props => [status, conversation, sending, error, replyingTo];
}

/// Discussion avec le vendeur. Rafraîchie toutes les 20 s tant que l'écran est ouvert
/// (les notifications push déclencheront aussi [refresh]).
class ConversationCubit extends Cubit<ConversationState> {
  ConversationCubit(this._repository, {this.pollEvery = const Duration(seconds: 20)})
    : super(const ConversationState());

  final MessagingRepository _repository;
  final Duration pollEvery;
  Timer? _timer;

  Future<void> start() async {
    await refresh();
    _timer?.cancel();
    _timer = Timer.periodic(pollEvery, (_) => refresh());
  }

  Future<void> refresh() async {
    if (state.conversation == null) emit(state.copyWith(status: LoadStatus.loading));
    try {
      emit(state.copyWith(status: LoadStatus.success, conversation: await _repository.mine()));
    } on AppException catch (e) {
      emit(state.copyWith(status: state.conversation == null ? LoadStatus.failure : state.status, error: e.message));
    }
  }

  /// Répondre à un message précis (glisser la bulle ou appui long → « Répondre »).
  void replyTo(Message m) {
    if (m.pending) return;
    emit(state.copyWith(replyingTo: () => m));
  }

  void cancelReply() => emit(state.copyWith(replyingTo: () => null));

  Future<bool> send(String text, {String? itemId, String? orderId}) async {
    final conv = state.conversation;
    final body = text.trim();
    if (conv == null || body.isEmpty || state.sending) return false;
    final target = state.replyingTo;
    // Affichage optimiste : la bulle apparaît tout de suite.
    final optimistic = Message(
      id: 'pending-${DateTime.now().microsecondsSinceEpoch}',
      body: body,
      fromClient: true,
      createdAt: DateTime.now(),
      replyTo: target == null ? null : MessageQuote.of(target),
      pending: true,
    );
    emit(
      state.copyWith(
        sending: true,
        replyingTo: () => null,
        conversation: conv.withMessages([...conv.messages, optimistic]),
      ),
    );
    try {
      final updated = await _repository.send(conv.id, body, itemId: itemId, orderId: orderId, replyToId: target?.id);
      emit(state.copyWith(sending: false, conversation: updated));
      return true;
    } on AppException catch (e) {
      // Échec : la citation revient avec le texte, pour réessayer tel quel.
      emit(state.copyWith(sending: false, conversation: conv, error: e.message, replyingTo: () => target));
      return false;
    }
  }

  /// Envoi d'une photo, affichée tout de suite depuis le téléphone.
  Future<bool> sendPhoto(String path, {String? caption}) async {
    final conv = state.conversation;
    if (conv == null || state.sending) return false;
    final target = state.replyingTo;
    final optimistic = Message(
      id: 'pending-${DateTime.now().microsecondsSinceEpoch}',
      body: caption?.trim() ?? '',
      fromClient: true,
      kind: MessageKind.photo,
      createdAt: DateTime.now(),
      replyTo: target == null ? null : MessageQuote.of(target),
      localPhotoPath: path,
      pending: true,
    );
    emit(
      state.copyWith(
        sending: true,
        replyingTo: () => null,
        conversation: conv.withMessages([...conv.messages, optimistic]),
      ),
    );
    try {
      final updated = await _repository.sendPhoto(conv.id, path, caption: caption?.trim(), replyToId: target?.id);
      emit(state.copyWith(sending: false, conversation: updated));
      return true;
    } on AppException catch (e) {
      emit(state.copyWith(sending: false, conversation: conv, error: e.message, replyingTo: () => target));
      return false;
    }
  }

  /// Action sur un message : la discussion renvoyée par l'API remplace la locale.
  /// Renvoie `false` (et l'erreur dans l'état) en cas d'échec.
  Future<bool> _act(Future<Conversation> Function(String conversationId) call) async {
    final conv = state.conversation;
    if (conv == null) return false;
    try {
      emit(state.copyWith(conversation: await call(conv.id)));
      return true;
    } on AppException catch (e) {
      emit(state.copyWith(error: e.message));
      return false;
    }
  }

  Future<bool> togglePin(Message m) => _act((id) => _repository.setPinned(id, m.id, !m.pinned));

  Future<bool> toggleStar(Message m) => _act((id) => _repository.setStarred(id, m.id, !m.starred));

  Future<bool> report(Message m, ReportReason reason, {String? comment}) =>
      _act((id) => _repository.report(id, m.id, reason, comment: comment));

  Future<bool> delete(Message m, {required bool forEveryone}) async {
    if (state.replyingTo?.id == m.id) cancelReply();
    return _act((id) => _repository.delete(id, m.id, forEveryone: forEveryone));
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
