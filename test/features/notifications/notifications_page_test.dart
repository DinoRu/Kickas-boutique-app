import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gocab_mobile/app/router/routes.dart';
import 'package:gocab_mobile/core/di/injection.dart';
import 'package:gocab_mobile/core/utils/paged.dart';
import 'package:gocab_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:gocab_mobile/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:gocab_mobile/features/notifications/presentation/bloc/notification_badge_cubit.dart';
import 'package:gocab_mobile/features/notifications/presentation/pages/notifications_page.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

void main() {
  late MockNotificationsRepository repo;

  setUpAll(() => initializeDateFormatting('fr_FR'));

  AppNotification note(String id, String title, String route) => AppNotification(
    id: id,
    kind: NotificationKind.message,
    title: title,
    body: 'Bonjour',
    createdAt: DateTime(2026, 12, 14, 10),
    route: route,
  );

  setUp(() async {
    repo = MockNotificationsRepository();
    when(
      () => repo.list(
        page: any(named: 'page'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer(
      (_) async => Paged(
        items: [note('n1', 'Message du vendeur', Routes.messages), note('n2', 'Commande prête', Routes.order('o1'))],
        total: 2,
        page: 1,
        pages: 1,
      ),
    );
    when(() => repo.markRead(any())).thenAnswer((_) async {});
    when(() => repo.unreadCount()).thenAnswer((_) async => 2);
    await sl.reset();
    sl.registerSingleton<NotificationsRepository>(repo);
  });

  tearDown(sl.reset);

  /// Même structure que l'application : onglets dans un shell, notifications et commandes par-dessus.
  Future<void> pump(WidgetTester tester) async {
    final rootKey = GlobalKey<NavigatorState>();
    final router = GoRouter(
      navigatorKey: rootKey,
      initialLocation: Routes.home,
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => Scaffold(body: shell),
          branches: [
            StatefulShellBranch(
              routes: [GoRoute(path: Routes.home, builder: (_, _) => const Text('Accueil'))],
            ),
            StatefulShellBranch(
              routes: [GoRoute(path: Routes.messages, builder: (_, _) => const Text('Écran messages'))],
            ),
          ],
        ),
        GoRoute(path: Routes.notifications, parentNavigatorKey: rootKey, builder: (_, _) => const NotificationsPage()),
        GoRoute(
          path: '/boutique/commandes/:id',
          parentNavigatorKey: rootKey,
          builder: (_, s) => Text('Écran commande ${s.pathParameters['id']}'),
        ),
      ],
    );
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => NotificationBadgeCubit(repo),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    router.push(Routes.notifications);
    await tester.pumpAndSettle();
  }

  testWidgets('a seller message opens the Messages tab without error', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Message du vendeur'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Écran messages'), findsOneWidget);
    verify(() => repo.markRead('n1')).called(1);
  });

  testWidgets('an order notification opens the order on top, back returns to the list', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Commande prête'));
    await tester.pumpAndSettle();
    expect(find.text('Écran commande o1'), findsOneWidget);
    GoRouter.of(tester.element(find.text('Écran commande o1'))).pop();
    await tester.pumpAndSettle();
    expect(find.text('Message du vendeur'), findsOneWidget);
  });

  test('tab screens are recognised', () {
    expect(Routes.isTab(Routes.messages), isTrue);
    expect(Routes.isTab('${Routes.messages}?c=1'), isTrue);
    expect(Routes.isTab(Routes.home), isTrue);
    expect(Routes.isTab('${Routes.catalogue}/b/m'), isTrue);
    expect(Routes.isTab(Routes.order('o1')), isFalse);
    expect(Routes.isTab(Routes.notifications), isFalse);
  });
}
