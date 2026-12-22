import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/app/live_updates.dart';
import 'package:gocab_mobile/core/utils/paged.dart';
import 'package:gocab_mobile/features/messaging/presentation/bloc/unread_cubit.dart';
import 'package:gocab_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:gocab_mobile/features/notifications/presentation/bloc/notification_badge_cubit.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/mocks.dart';

void main() {
  late MockMessagingRepository messaging;
  late MockNotificationsRepository notifs;
  late UnreadCubit unread;
  late NotificationBadgeCubit badge;
  late List<AppNotification> shown;
  late bool reading;
  late LiveUpdates live;

  final reply = AppNotification(
    id: 'n2',
    kind: NotificationKind.message,
    title: 'Allô Kickas vous a répondu',
    body: 'Oui, elle est compatible.',
    createdAt: DateTime(2026, 12, 14),
    route: '/boutique/messages',
  );

  void serverHas({required int messages, required int notifications}) {
    when(() => messaging.unreadCount()).thenAnswer((_) async => messages);
    when(() => notifs.unreadCount()).thenAnswer((_) async => notifications);
  }

  setUp(() {
    messaging = MockMessagingRepository();
    notifs = MockNotificationsRepository();
    unread = UnreadCubit(messaging);
    badge = NotificationBadgeCubit(notifs);
    shown = [];
    reading = false;
    when(() => notifs.list(limit: any(named: 'limit')))
        .thenAnswer((_) async => Paged(items: [reply], total: 1, page: 1, pages: 1));
    live = LiveUpdates(
      unread: unread,
      notifications: badge,
      repository: notifs,
      onNotification: shown.add,
      isReadingMessages: () => reading,
      every: const Duration(hours: 1),
    );
  });

  tearDown(() {
    live.stop();
    unread.close();
    badge.close();
  });

  test('the first reading updates the badges without a banner', () async {
    serverHas(messages: 2, notifications: 3);
    await live.tick();
    expect((unread.state, badge.state), (2, 3));
    expect(shown, isEmpty, reason: 'nothing new since the app opened');
  });

  test('a reply from Allô Kickas updates the Messages badge and shows a banner', () async {
    serverHas(messages: 0, notifications: 0);
    await live.tick();
    serverHas(messages: 1, notifications: 1);
    await live.tick();
    expect(unread.state, 1);
    expect(badge.state, 1);
    expect(shown, [reply]);

    // Rien de neuf : pas de second bandeau.
    await live.tick();
    expect(shown, hasLength(1));
  });

  test('while the conversation is open, the Messages badge is not reset', () async {
    serverHas(messages: 0, notifications: 0);
    await live.tick();
    reading = true;
    serverHas(messages: 1, notifications: 1);
    await live.tick();
    expect(unread.state, 0);
    verify(() => messaging.unreadCount()).called(1);
  });

  test('a network error keeps the last values and the loop going', () async {
    serverHas(messages: 1, notifications: 1);
    await live.tick();
    when(() => messaging.unreadCount()).thenThrow(Exception('hors ligne'));
    when(() => notifs.unreadCount()).thenThrow(Exception('hors ligne'));
    await live.tick();
    expect((unread.state, badge.state), (1, 1));
    serverHas(messages: 2, notifications: 2);
    await live.tick();
    expect(unread.state, 2);
  });

  test('start polls right away, stop ends it', () async {
    serverHas(messages: 1, notifications: 0);
    live.start();
    expect(live.running, isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(unread.state, 1);
    live.stop();
    expect(live.running, isFalse);
  });
}
