import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/bloc/load_status.dart';
import '../../../../core/error/app_exception.dart';
import '../../domain/entities/order.dart';
import '../../domain/repositories/orders_repository.dart';

class OrderDetailState extends Equatable {
  const OrderDetailState({
    this.status = LoadStatus.initial,
    this.order,
    this.busy = false,
    this.payment,
    this.message,
    this.error,
  });

  final LoadStatus status;
  final Order? order;
  final bool busy;

  /// Page de paiement à ouvrir (consommée par l'écran).
  final PaymentSession? payment;
  final String? message;
  final String? error;

  OrderDetailState copyWith({
    LoadStatus? status,
    Order? order,
    bool? busy,
    PaymentSession? payment,
    String? message,
    String? error,
  }) => OrderDetailState(
    status: status ?? this.status,
    order: order ?? this.order,
    busy: busy ?? this.busy,
    payment: payment,
    message: message,
    error: error,
  );

  @override
  List<Object?> get props => [status, order, busy, payment, message, error];
}

class OrderDetailCubit extends Cubit<OrderDetailState> {
  OrderDetailCubit(this._repository, this.orderId) : super(const OrderDetailState());

  final OrdersRepository _repository;
  final String orderId;

  Future<void> load() async {
    if (state.order == null) emit(state.copyWith(status: LoadStatus.loading));
    try {
      emit(state.copyWith(status: LoadStatus.success, order: await _repository.get(orderId)));
    } on AppException catch (e) {
      emit(state.copyWith(status: state.order == null ? LoadStatus.failure : state.status, error: e.message));
    }
  }

  Future<void> cancel() => _act(() => _repository.cancel(orderId), 'Commande annulée');

  Future<void> confirmReceived() => _act(() => _repository.confirmReceived(orderId), 'Réception confirmée, merci !');

  /// Au retour de la page de paiement : le statut fait foi côté API, jamais côté navigateur.
  Future<void> refreshPayment() => _act(() => _repository.refreshPayment(orderId), null);

  Future<void> pay() async {
    final order = state.order;
    if (order == null || state.busy) return;
    emit(state.copyWith(busy: true));
    try {
      final session = await _repository.startPayment(orderId, operator: order.paymentOperator);
      emit(state.copyWith(busy: false, payment: session));
    } on AppException catch (e) {
      emit(state.copyWith(busy: false, error: e.message));
    }
  }

  /// Mode test : issue choisie dans la feuille de paiement de l'application.
  Future<void> simulatePayment(PaymentSession session, String outcome) =>
      _act(() => _repository.simulatePayment(session.transactionId, outcome), switch (outcome) {
        'success' => 'Paiement reçu, merci !',
        'failure' => null,
        _ => null,
      }, error: outcome == 'failure' ? 'Le paiement a échoué. Vous pouvez réessayer.' : null);

  Future<void> _act(Future<Order> Function() call, String? success, {String? error}) async {
    emit(state.copyWith(busy: true));
    try {
      emit(state.copyWith(busy: false, order: await call(), message: success, error: error));
    } on AppException catch (e) {
      emit(state.copyWith(busy: false, error: e.message));
    }
  }
}
