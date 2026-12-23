import 'package:equatable/equatable.dart';

enum NotificationKind {
  message,
  orderStatus,
  payment,
  restock,
  priceDrop;

  static NotificationKind parse(String? v) => switch (v) {
    'message' => message,
    'payment' => payment,
    'restock' => restock,
    'price_drop' => priceDrop,
    _ => orderStatus,
  };
}

class AppNotification extends Equatable {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.createdAt,
    this.route,
    this.readAt,
  });

  final String id;
  final NotificationKind kind;
  final String title;
  final String body;

  /// Écran à ouvrir au toucher (`/boutique/commandes/<id>`, `/boutique/messages`).
  final String? route;
  final DateTime? readAt;
  final DateTime? createdAt;

  bool get isRead => readAt != null;

  AppNotification markRead() => AppNotification(
    id: id,
    kind: kind,
    title: title,
    body: body,
    route: route,
    createdAt: createdAt,
    readAt: readAt ?? DateTime.now(),
  );

  @override
  List<Object?> get props => [id, readAt];
}
