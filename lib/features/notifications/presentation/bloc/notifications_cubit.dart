import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/bloc/load_status.dart';
import '../../../../core/error/app_exception.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/repositories/notifications_repository.dart';

class NotificationsState extends Equatable {
  const NotificationsState({
    this.status = LoadStatus.initial,
    this.items = const [],
    this.page = 0,
    this.hasMore = false,
    this.loadingMore = false,
    this.error,
  });

  final LoadStatus status;
  final List<AppNotification> items;
  final int page;
  final bool hasMore;
  final bool loadingMore;
  final String? error;

  int get unread => items.where((n) => !n.isRead).length;

  NotificationsState copyWith({
    LoadStatus? status,
    List<AppNotification>? items,
    int? page,
    bool? hasMore,
    bool? loadingMore,
    String? error,
  }) => NotificationsState(
    status: status ?? this.status,
    items: items ?? this.items,
    page: page ?? this.page,
    hasMore: hasMore ?? this.hasMore,
    loadingMore: loadingMore ?? this.loadingMore,
    error: error,
  );

  @override
  List<Object?> get props => [status, items, page, hasMore, loadingMore, error];
}

/// Liste des notifications : pagination, lecture (optimiste) et « tout marquer comme lu ».
class NotificationsCubit extends Cubit<NotificationsState> {
  NotificationsCubit(this._repository, {this.onUnreadChanged}) : super(const NotificationsState());

  final NotificationsRepository _repository;

  /// Garde la pastille de la cloche à jour.
  final void Function(int unread)? onUnreadChanged;

  static const _limit = 20;

  Future<void> load() async {
    emit(state.copyWith(status: state.items.isEmpty ? LoadStatus.loading : state.status));
    try {
      final page = await _repository.list(limit: _limit);
      emit(NotificationsState(status: LoadStatus.success, items: page.items, page: 1, hasMore: page.hasMore));
      onUnreadChanged?.call(await _repository.unreadCount());
    } on AppException catch (e) {
      emit(state.copyWith(status: LoadStatus.failure, error: e.message));
    }
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.loadingMore) return;
    emit(state.copyWith(loadingMore: true));
    try {
      final page = await _repository.list(page: state.page + 1, limit: _limit);
      emit(
        state.copyWith(
          items: [...state.items, ...page.items],
          page: state.page + 1,
          hasMore: page.hasMore,
          loadingMore: false,
        ),
      );
    } on AppException catch (e) {
      emit(state.copyWith(loadingMore: false, error: e.message));
    }
  }

  Future<void> open(AppNotification n) async {
    if (n.isRead) return;
    _replace(n.markRead());
    try {
      await _repository.markRead(n.id);
    } on AppException {
      // La lecture sera reprise au prochain chargement.
    }
  }

  Future<void> markAllRead() async {
    if (state.unread == 0) return;
    final before = state.items;
    emit(state.copyWith(items: [for (final n in before) n.markRead()]));
    onUnreadChanged?.call(0);
    try {
      await _repository.markAllRead();
    } on AppException catch (e) {
      emit(state.copyWith(items: before, error: e.message));
      onUnreadChanged?.call(before.where((n) => !n.isRead).length);
    }
  }

  void _replace(AppNotification n) {
    emit(state.copyWith(items: [for (final x in state.items) x.id == n.id ? n : x]));
    onUnreadChanged?.call(state.unread);
  }
}
