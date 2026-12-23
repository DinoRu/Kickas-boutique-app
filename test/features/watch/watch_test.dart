import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gocab_mobile/app/router/routes.dart';
import 'package:gocab_mobile/core/di/injection.dart';
import 'package:gocab_mobile/core/error/app_exception.dart';
import 'package:gocab_mobile/core/network/session_events.dart';
import 'package:gocab_mobile/core/push/push_registrar.dart';
import 'package:gocab_mobile/core/utils/paged.dart';
import 'package:gocab_mobile/features/auth/domain/entities/app_user.dart';
import 'package:gocab_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product.dart';
import 'package:gocab_mobile/features/watch/domain/watch_repository.dart';
import 'package:gocab_mobile/features/watch/presentation/favorites_page.dart';
import 'package:gocab_mobile/features/watch/presentation/watch_buttons.dart';
import 'package:gocab_mobile/features/watch/presentation/watch_cubit.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

const _user = AppUser(id: 'u1', username: 'awa', fullName: 'Awa', role: 'client');

void main() {
  late MockWatchRepository repo;
  late MockPushMessaging push;
  late WatchCubit cubit;

  setUp(() async {
    repo = MockWatchRepository();
    push = MockPushMessaging();
    cubit = WatchCubit(repo);
    when(() => repo.setFavorite(any(), any())).thenAnswer((_) async {});
    when(() => repo.setStockAlert(any(), any())).thenAnswer((_) async {});
    when(push.start).thenAnswer((_) async => true);
    when(push.ask).thenAnswer((_) async => false);
    await sl.reset();
    sl
      ..registerSingleton<WatchRepository>(repo)
      ..registerSingleton(PushRegistrar(push, MockApiClient()));
  });
  tearDown(sl.reset);

  Future<AuthBloc> pump(WidgetTester tester, Widget page, {bool signedIn = true}) async {
    final auth = AuthBloc(MockAuthRepository(), sessionEvents: SessionEvents());
    if (signedIn) auth.add(const AuthLoggedIn(_user));
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => page),
        GoRoute(
          path: Routes.login,
          builder: (context, _) => TextButton(
            onPressed: () {
              auth.add(const AuthLoggedIn(_user));
              context.pop();
            },
            child: const Text('connexion'),
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: auth),
          BlocProvider.value(value: cubit),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    return auth;
  }

  test('a refused change is undone and explained', () async {
    when(() => repo.setStockAlert('p1', true)).thenThrow(const AppException('Déjà en stock.', statusCode: 400));
    expect(await cubit.setStockAlert('p1', true), 'Déjà en stock.');
    expect(cubit.state.stockAlerts, isEmpty);
  });

  test('a change made while the list loads is not lost', () async {
    final answer = Completer<({Set<String> favorites, Set<String> stockAlerts})>();
    when(repo.watched).thenAnswer((_) => answer.future);
    cubit.load();
    final change = cubit.setFavorite('p1', true);
    answer.complete((favorites: {'p9'}, stockAlerts: <String>{}));
    await change;
    expect(cubit.state.favorites, {'p1', 'p9'});
  });

  testWidgets('the heart turns on, then off, and asks for notifications once useful', (tester) async {
    await pump(tester, const Scaffold(body: FavoriteButton(productId: 'p1')));
    await tester.tap(find.byType(FavoriteButton));
    await tester.pump();
    await tester.pump();
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    expect(find.textContaining('si le prix baisse'), findsOneWidget);
    verify(push.ask).called(1);
    await tester.tap(find.byType(FavoriteButton));
    await tester.pump();
    expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
    verify(() => repo.setFavorite('p1', false)).called(1);
    verifyNever(push.ask);
  });

  testWidgets('a guest signs in, and the alert is set without a second tap', (tester) async {
    await pump(tester, const Scaffold(body: StockAlertButton(productId: 'p1')), signedIn: false);
    await tester.tap(find.text('Prévenez-moi du retour en stock'));
    await tester.pumpAndSettle();
    verifyNever(() => repo.setStockAlert(any(), any()));
    await tester.tap(find.text('connexion'));
    await tester.pumpAndSettle();
    verify(() => repo.setStockAlert('p1', true)).called(1);
    expect(find.text('Vous serez prévenu · Annuler'), findsOneWidget);
  });

  testWidgets('favorites list the parts, and explain themselves when empty', (tester) async {
    when(() => repo.favorites(page: 1)).thenAnswer(
      (_) async => const Paged(
        items: [Product(id: 'p1', reference: 'R1', designation: 'Alternateur', priceTtc: 9000, orderable: true)],
        total: 1,
        page: 1,
        pages: 1,
      ),
    );
    await pump(tester, const FavoritesPage());
    expect(find.text('Alternateur'), findsOneWidget);

    when(() => repo.favorites(page: 1)).thenAnswer((_) async => const Paged(items: [], total: 0, page: 1, pages: 1));
    await tester.pumpWidget(const SizedBox());
    await pump(tester, const FavoritesPage());
    expect(find.text('Aucun favori'), findsOneWidget);
  });
}
