import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/core/di/injection.dart';
import 'package:gocab_mobile/core/network/session_events.dart';
import 'package:gocab_mobile/core/utils/paged.dart';
import 'package:gocab_mobile/features/account/domain/entities/profile.dart';
import 'package:gocab_mobile/features/account/domain/repositories/account_repository.dart';
import 'package:gocab_mobile/features/auth/domain/entities/app_user.dart';
import 'package:gocab_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/catalogue_facets.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product_query.dart';
import 'package:gocab_mobile/features/catalogue/domain/repositories/catalogue_repository.dart';
import 'package:gocab_mobile/features/catalogue/presentation/home/pages/home_page.dart';
import 'package:gocab_mobile/features/cart/domain/entities/checkout.dart';
import 'package:gocab_mobile/features/location/presentation/bloc/location_cubit.dart';
import 'package:gocab_mobile/features/notifications/presentation/bloc/notification_badge_cubit.dart';
import 'package:gocab_mobile/features/orders/domain/repositories/orders_repository.dart';
import 'package:gocab_mobile/features/statuses/domain/entities/shop_status.dart';
import 'package:gocab_mobile/features/statuses/presentation/bloc/statuses_cubit.dart';
import 'package:gocab_mobile/features/videos/domain/entities/shop_video.dart';
import 'package:gocab_mobile/features/videos/domain/repositories/videos_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

void main() {
  setUpAll(() => registerFallbackValue(const ProductQuery()));

  Future<void> pump(WidgetTester tester) async {
    final catalogue = MockCatalogueRepository();
    final account = MockAccountRepository();
    final orders = MockOrdersRepository();
    final cart = MockCartRepository();
    final store = MockLocationStore();
    final notifications = MockNotificationsRepository();
    final statuses = MockStatusesRepository();
    when(statuses.active).thenAnswer(
      (_) async => const [
        ShopStatus(
          id: 's1',
          title: 'Promo freinage',
          mediaUrl: '/m',
          posterUrl: '/p',
          thumbnailUrl: '/t',
          isVideo: true,
        ),
      ],
    );

    final videos = MockVideosRepository();
    when(() => videos.feed()).thenAnswer(
      (_) async => const VideoPage(
        since: 's',
        items: [
          ShopVideo(id: 'v1', title: 'Plaquettes qui crient', mediaUrl: '/m', posterUrl: '/p', thumbnailUrl: '/t'),
        ],
      ),
    );

    when(() => catalogue.facets(forceRefresh: any(named: 'forceRefresh'))).thenAnswer(
      (_) async => const CatalogueFacets(
        categoryCards: [
          CategoryCard(name: 'Freinage', productCount: 6),
          CategoryCard(name: 'Filtration', productCount: 5),
          CategoryCard(name: 'Suspension', productCount: 4),
        ],
        brands: [
          FacetBrand(id: 'b1', name: 'TOYOTA', productCount: 3),
          FacetBrand(id: 'b2', name: 'BESTUNE', productCount: 9),
          FacetBrand(id: 'b3', name: 'ZOTYE'),
        ],
      ),
    );
    when(
      () => catalogue.products(
        any(),
        page: any(named: 'page'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer(
      (_) async => Paged(
        items: [
          for (var i = 0; i < 8; i++) Product(id: 'p$i', reference: 'R$i', designation: 'Pièce $i', priceTtc: 1000),
        ],
        total: 8,
        page: 1,
        pages: 1,
      ),
    );
    when(() => account.vehicles()).thenAnswer((_) async => const <Vehicle>[]);
    when(() => orders.list(limit: any(named: 'limit')))
        .thenAnswer((_) async => const Paged(items: [], total: 0, page: 1, pages: 0));
    when(() => store.read()).thenAnswer((_) async => null);
    when(() => cart.addresses()).thenAnswer(
      (_) async => const [
        DeliveryAddress(
          id: 'a1',
          label: 'Maison',
          recipient: 'Awa',
          phone: '07',
          city: 'Abidjan',
          area: 'Cocody',
          isDefault: true,
        ),
      ],
    );
    when(() => notifications.unreadCount()).thenAnswer((_) async => 3);

    await sl.reset();
    sl
      ..registerSingleton<CatalogueRepository>(catalogue)
      ..registerSingleton<AccountRepository>(account)
      ..registerSingleton<OrdersRepository>(orders)
      ..registerSingleton<VideosRepository>(videos);

    final auth = AuthBloc(MockAuthRepository(), sessionEvents: SessionEvents())
      ..add(const AuthLoggedIn(AppUser(id: 'u', username: 'awa', fullName: 'Awa Koné', role: 'client')));
    final location = LocationCubit(cart, store, MockPositionProvider());
    final badge = NotificationBadgeCubit(notifications);
    await location.load();
    await badge.refresh();

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: auth),
          BlocProvider.value(value: location),
          BlocProvider.value(value: badge),
          BlocProvider(create: (_) => StatusesCubit(statuses)..load()),
        ],
        child: const MaterialApp(home: HomePage()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('header shows only the delivery place and the bell badge', (tester) async {
    await pump(tester);
    expect(find.text('Cocody, Abidjan'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.textContaining('Bonjour'), findsNothing);
    expect(find.textContaining('Kickas'), findsNothing);
    expect(find.text('Tout'), findsOneWidget);
    expect(find.text('Freinage'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('videos are offered on the home', (tester) async {
    await pump(tester);
    await tester.scrollUntilVisible(find.text('Plaquettes qui crient'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('En vidéo'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('statuses are shown as bubbles at the top', (tester) async {
    await pump(tester);
    expect(find.bySemanticsLabel('Statut : Promo freinage, vidéo'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Promo freinage')).dy, lessThan(tester.getTopLeft(find.text('Catégories')).dy));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the orange button of the search bar opens the filters, on the home tab', (tester) async {
    await pump(tester);
    await tester.tap(find.bySemanticsLabel('Filtrer les pièces'));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(find.text('Filtres'), findsOneWidget);
    expect(find.text('Mon véhicule'), findsOneWidget);
    expect(find.text('Voir 8 pièces'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('all brands show only their logo (Bestune: FAW), best stocked first', (tester) async {
    await pump(tester);
    await tester.dragUntilVisible(find.text('Marques'), find.byType(CustomScrollView), const Offset(0, -200));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(SvgPicture), findsNWidgets(2)); // Toyota, et Bestune avec le logo FAW
    expect(find.text('BESTUNE'), findsNothing);
    expect(find.text('ZOTYE'), findsOneWidget); // pas de logo : le nom
    expect(find.bySemanticsLabel('ZOTYE, bientôt disponible'), findsOneWidget); // sans pièce : estompée
    // Les mieux fournies d'abord : Bestune (9), Toyota (3), puis Zotye (0).
    final x = [
      for (final n in ['BESTUNE', 'TOYOTA', 'ZOTYE']) tester.getCenter(find.bySemanticsLabel(RegExp('^$n'))).dx,
    ];
    expect(x, orderedEquals([...x]..sort()));
    expect(find.text('Toyota'), findsNothing); // logo seul, sans titre
    expect(find.text('3 pièces'), findsNothing); // ni nombre de pièces
    expect(find.bySemanticsLabel('TOYOTA'), findsOneWidget); // nom lu par le lecteur d'écran
    expect(tester.takeException(), isNull);
  });

  testWidgets('the search bar stays pinned at the top when scrolling', (tester) async {
    await pump(tester);
    final search = find.text('Pièce, référence, 5W-40…');
    final before = tester.getTopLeft(search).dy;

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1200));
    await tester.pump(const Duration(milliseconds: 300));

    final after = tester.getTopLeft(search).dy;
    expect(after, lessThan(before), reason: 'moves up as the header collapses');
    expect(after, greaterThan(0), reason: 'still on screen, pinned under the status bar');
    expect(search.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    // Arrête le défilement automatique des bannières.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('no layout overflow on a phone with large text', (tester) async {
    tester.view.physicalSize = const Size(375 * 3, 812 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pump(tester);
    for (var i = 0; i < 6; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull, reason: 'scroll step $i');
    }
    await tester.pumpWidget(const SizedBox());
  });
}
