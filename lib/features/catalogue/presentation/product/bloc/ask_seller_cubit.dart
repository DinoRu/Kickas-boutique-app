import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/error/app_exception.dart';
import '../../../../messaging/domain/repositories/messaging_repository.dart';

class AskSellerState extends Equatable {
  const AskSellerState({this.sending = false, this.sent = false, this.error});

  final bool sending;
  final bool sent;
  final String? error;

  @override
  List<Object?> get props => [sending, sent, error];
}

/// Question au vendeur depuis la fiche : le message part avec la carte de la pièce.
class AskSellerCubit extends Cubit<AskSellerState> {
  AskSellerCubit(this._messaging, this.productId) : super(const AskSellerState());

  final MessagingRepository _messaging;
  final String productId;

  Future<void> send(String text) async {
    final body = text.trim();
    if (body.isEmpty || state.sending) return;
    emit(const AskSellerState(sending: true));
    try {
      final conversation = await _messaging.mine();
      await _messaging.send(conversation.id, body, itemId: productId);
      emit(const AskSellerState(sent: true));
    } on AppException catch (e) {
      emit(AskSellerState(error: e.message));
    }
  }
}
