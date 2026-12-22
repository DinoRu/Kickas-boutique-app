import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/core/error/app_exception.dart';
import 'package:gocab_mobile/core/utils/paged.dart';
import 'package:gocab_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:gocab_mobile/features/notifications/presentation/bloc/notifications_cubit.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

void main() {
  late MockNotificationsRepository repo;
  late List<int> badge;
  final a = AppNotification(
    id: 'n1',
    kind: NotificationKind.orderStatus,
    title: 'Commande expédiée',
    body: '…',
    createdAt: DateTime(2026),
  );
  final b = AppNotification(
    id: 'n2',
    kind: NotificationKind.message,
    title: 'Message',
    body: '…',
    createdAt: DateTime(2026),
  );

  setUp(() {
    repo = MockNotificationsRepository();
    badge = [];
    when(
      () => repo.list(
        page: any(named: 'page'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer((_) async => Paged(items: [a, b], total: 2, page: 1, pages: 1));
    when(() => repo.unreadCount()).thenAnswer((_) async => 2);
    when(() => repo.markRead(any())).thenAnswer((_) async {});
  });

  NotificationsCubit build() => NotificationsCubit(repo, onUnreadChanged: badge.add);

  blocTest<NotificationsCubit, NotificationsState>(
    'opening a notification marks it read and lowers the badge',
    build: build,
    act: (c) async {
      await c.load();
      await c.open(c.state.items.first);
    },
    verify: (c) {
      expect(c.state.items.first.isRead, isTrue);
      expect(badge.last, 1);
      verify(() => repo.markRead('n1')).called(1);
    },
  );

  blocTest<NotificationsCubit, NotificationsState>(
    'mark all read rolls back if the server refuses',
    setUp: () => when(() => repo.markAllRead()).thenThrow(AppException.network()),
    build: build,
    act: (c) async {
      await c.load();
      await c.markAllRead();
    },
    verify: (c) {
      expect(c.state.unread, 2);
      expect(badge.last, 2);
    },
  );
}
