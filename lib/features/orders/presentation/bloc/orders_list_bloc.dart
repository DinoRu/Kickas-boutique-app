import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/bloc/load_status.dart';
import '../../../../core/error/app_exception.dart';
import '../../domain/entities/order.dart';
import '../../domain/repositories/orders_repository.dart';

sealed class OrdersListEvent {
  const OrdersListEvent();
}

final class OrdersRequested extends OrdersListEvent {
  const OrdersRequested();
}

final class OrdersNextPageRequested extends OrdersListEvent {
  const OrdersNextPageRequested();
}

class OrdersListState extends Equatable {
  const OrdersListState({
    this.status = LoadStatus.initial,
    this.orders = const [],
    this.page = 0,
    this.hasMore = false,
    this.loadingMore = false,
    this.error,
  });

  final LoadStatus status;
  final List<Order> orders;
  final int page;
  final bool hasMore;
  final bool loadingMore;
  final String? error;

  @override
  List<Object?> get props => [status, orders, page, hasMore, loadingMore, error];
}

class OrdersListBloc extends Bloc<OrdersListEvent, OrdersListState> {
  OrdersListBloc(this._repository) : super(const OrdersListState()) {
    on<OrdersRequested>(_onRequested, transformer: restartable());
    on<OrdersNextPageRequested>(_onNext, transformer: droppable());
  }

  final OrdersRepository _repository;

  Future<void> _onRequested(OrdersRequested e, Emitter<OrdersListState> emit) async {
    if (state.orders.isEmpty) {
      emit(const OrdersListState(status: LoadStatus.loading));
    }
    try {
      final page = await _repository.list();
      emit(OrdersListState(status: LoadStatus.success, orders: page.items, page: page.page, hasMore: page.hasMore));
    } on AppException catch (err) {
      emit(OrdersListState(status: LoadStatus.failure, orders: state.orders, error: err.message));
    }
  }

  Future<void> _onNext(OrdersNextPageRequested e, Emitter<OrdersListState> emit) async {
    if (!state.hasMore) return;
    emit(
      OrdersListState(status: state.status, orders: state.orders, page: state.page, hasMore: true, loadingMore: true),
    );
    try {
      final page = await _repository.list(page: state.page + 1);
      emit(
        OrdersListState(
          status: LoadStatus.success,
          orders: [...state.orders, ...page.items],
          page: page.page,
          hasMore: page.hasMore,
        ),
      );
    } on AppException catch (err) {
      emit(
        OrdersListState(
          status: state.status,
          orders: state.orders,
          page: state.page,
          hasMore: true,
          error: err.message,
        ),
      );
    }
  }
}
