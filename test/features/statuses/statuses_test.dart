import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/app/router/routes.dart';
import 'package:gocab_mobile/core/error/app_exception.dart';
import 'package:gocab_mobile/core/media/video_autoplay.dart';
import 'package:gocab_mobile/features/cart/domain/entities/cart.dart';
import 'package:gocab_mobile/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product.dart';
import 'package:gocab_mobile/features/statuses/data/repositories/statuses_repository_impl.dart';
import 'package:gocab_mobile/features/statuses/domain/entities/shop_status.dart';
import 'package:gocab_mobile/features/statuses/presentation/bloc/statuses_cubit.dart';
import 'package:gocab_mobile/features/statuses/presentation/pages/status_viewer_page.dart';
import 'package:gocab_mobile/features/statuses/presentation/widgets/status_strip.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

const _part = Product(
  id: 'p1',
  reference: 'R1',
  designation: 'Plaquettes avant',
  priceTtc: 18000,
  stockQuantity: 3,
  orderable: true,
);

ShopStatus _status(
  String id, {
  StatusAction action = StatusAction.none,
  Product? product,
  bool video = false,
  DateTime? endsAt,
}) => ShopStatus(
  id: id,
  title: 'Statut $id',
  caption: 'Légende $id',
  mediaUrl: '/m/$id',
  posterUrl: '/p/$id',
  thumbnailUrl: '/t/$id',
  action: action,
  product: product,
  isVideo: video,
  sizeBytes: 2 * 1024 * 1024,
  endsAt: endsAt,
);

void main() {
  late MockStatusesRepository repo;
  late MockCartRepository cart;

  setUpAll(() => registerFallbackValue(StatusEvent.view));

  setUp(() {
    repo = MockStatusesRepository();
    cart = MockCartRepository();
    when(() => repo.record(any(), any())).thenAnswer((_) async {});
    when(() => cart.add(any(), any())).thenAnswer((_) async => const Cart());
  });

  Future<GoRouter> pump(
    WidgetTester tester,
    List<ShopStatus> items, {
    String location = '/boutique',
    VideoAutoplay autoplay = VideoAutoplay.always,
  }) async {
    when(() => repo.active()).thenAnswer((_) async => items);
    final cubit = StatusesCubit(repo);
    await cubit.load();
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: Routes.home,
          builder: (_, _) => const Scaffold(body: Column(children: [Text('Accueil'), StatusStrip()])),
        ),
        GoRoute(
          path: '/boutique/statuts/:id',
          builder: (_, s) => StatusViewerPage(statusId: s.pathParameters['id']!),
        ),
        GoRoute(path: '/boutique/produits/:id', builder: (_, s) => Text('Fiche ${s.pathParameters['id']}')),
        GoRoute(path: Routes.messages, builder: (_, _) => const Text('Messagerie')),
      ],
    );
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: cubit),
          BlocProvider(create: (_) => CartBloc(cart)),
          BlocProvider(create: (_) => VideoAutoplayController.memory(autoplay)),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    return router;
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  test('reads the API format', () {
    final s = StatusesRepositoryImpl.map({
      'id': 'a',
      'title': 'Promo',
      'media_type': 'video',
      'media_url': '/m',
      'poster_url': '/p',
      'thumbnail_url': '/t',
      'duration_ms': 8010,
      'size_bytes': 10,
      'action': 'cart',
      'product': null,
      'starts_at': '2026-12-22T10:00:00',
      'ends_at': '2026-12-23T10:00:00',
      'seen': true,
    });
    expect(s.isVideo, isTrue);
    expect(s.action, StatusAction.cart);
    expect(s.duration, const Duration(milliseconds: 8010));
    expect(s.isExpired(DateTime.utc(2026, 12, 23, 9)), isFalse);
    expect(s.isExpired(DateTime.utc(2026, 12, 23, 11)), isTrue);
  });

  test('a failed load keeps the home usable, a view is sent once', () async {
    when(() => repo.active()).thenThrow(const AppException.network());
    final cubit = StatusesCubit(repo);
    await cubit.load();
    expect(cubit.state.items, isEmpty);

    when(() => repo.active()).thenAnswer((_) async => [_status('a')]);
    await cubit.load();
    cubit
      ..viewed(cubit.state.items.first)
      ..viewed(cubit.state.items.first);
    expect(cubit.state.items.single.seen, isTrue);
    verify(() => repo.record('a', StatusEvent.view)).called(1);
  });

  testWidgets('bubble opens the viewer, photos advance alone, then the viewer closes', (tester) async {
    await pump(tester, [_status('a'), _status('b'), _status('old', endsAt: DateTime(2020))]);
    expect(find.text('Statut old'), findsNothing); // expiré : pas de bulle
    await tester.tap(find.text('Statut a'));
    await settle(tester);
    expect(find.text('Légende a'), findsOneWidget);

    await tester.pump(StatusViewerPage.photoDuration);
    await settle(tester);
    expect(find.text('Légende b'), findsOneWidget);
    verify(() => repo.record('b', StatusEvent.view)).called(1);

    await tester.pump(StatusViewerPage.photoDuration);
    await tester.pumpAndSettle();
    expect(find.text('Accueil'), findsOneWidget);
    expect(find.byType(StatusViewerPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tap right / left moves, holding pauses', (tester) async {
    await pump(tester, [_status('a'), _status('b')], location: '/boutique/statuts/a');
    await tester.tapAt(const Offset(700, 300));
    await settle(tester);
    expect(find.text('Légende b'), findsOneWidget);
    await tester.tapAt(const Offset(40, 300));
    await settle(tester);
    expect(find.text('Légende a'), findsOneWidget);

    final finger = await tester.startGesture(const Offset(400, 300));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 20));
    expect(find.text('Légende a'), findsOneWidget);
    await finger.up();
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the button adds the part to the cart and the click is counted', (tester) async {
    await pump(tester, [_status('a', action: StatusAction.cart, product: _part)], location: '/boutique/statuts/a');
    await tester.tap(find.text('Ajouter au panier'));
    await tester.pump();
    verify(() => cart.add('p1', 1)).called(1);
    verify(() => repo.record('a', StatusEvent.click)).called(1);
    await settle(tester);
    expect(find.text('Ajouté au panier'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('opening the part pauses the status, coming back resumes it', (tester) async {
    final router = await pump(tester, [
      _status('a', action: StatusAction.product, product: _part),
    ], location: '/boutique/statuts/a');
    await tester.tap(find.text('Voir la pièce'));
    await settle(tester);
    expect(find.text('Fiche p1'), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
    router.pop();
    await settle(tester);
    expect(find.text('Légende a'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('chat without a part opens the messages', (tester) async {
    await pump(tester, [_status('a', action: StatusAction.chat)], location: '/boutique/statuts/a');
    await tester.tap(find.text('Discuter avec l\'équipe'));
    await settle(tester);
    expect(find.text('Messagerie'), findsOneWidget);
  });

  testWidgets('data saver: the video waits for a tap and shows its size', (tester) async {
    await pump(tester, [_status('a', video: true)], location: '/boutique/statuts/a', autoplay: VideoAutoplay.never);
    expect(find.text('Lire la vidéo · 2,0 Mo'), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('Légende a'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shared link to an expired status explains it', (tester) async {
    await pump(tester, [_status('a')], location: '/boutique/statuts/gone');
    expect(find.text('Ce statut n\'est plus disponible.'), findsOneWidget);
    await tester.tap(find.text('Voir la boutique'));
    await settle(tester);
    expect(find.text('Accueil'), findsOneWidget);
  });
}
