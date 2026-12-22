import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/core/network/session_events.dart';
import 'package:gocab_mobile/features/auth/domain/entities/app_user.dart';
import 'package:gocab_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:gocab_mobile/app/router/routes.dart';
import 'package:gocab_mobile/core/di/injection.dart';
import 'package:gocab_mobile/core/error/app_exception.dart';
import 'package:gocab_mobile/core/media/video_autoplay.dart';
import 'package:gocab_mobile/features/cart/domain/entities/cart.dart';
import 'package:gocab_mobile/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product.dart';
import 'package:gocab_mobile/features/videos/data/repositories/videos_repository_impl.dart';
import 'package:gocab_mobile/features/videos/domain/entities/shop_video.dart';
import 'package:gocab_mobile/features/videos/domain/repositories/videos_repository.dart';
import 'package:gocab_mobile/features/videos/presentation/bloc/video_feed_cubit.dart';
import 'package:gocab_mobile/features/videos/presentation/pages/video_feed_page.dart';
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

ShopVideo _video(String id, {Product? product, bool liked = false, int likes = 0, bool mine = false}) => ShopVideo(
  id: id,
  title: 'Vidéo $id',
  caption: 'Texte $id',
  mediaUrl: '/m/$id',
  posterUrl: '/p/$id',
  thumbnailUrl: '/t/$id',
  sizeBytes: 2 * 1024 * 1024,
  product: product,
  liked: liked,
  likeCount: likes,
  forMyVehicle: mine,
);

void main() {
  late MockVideosRepository repo;
  late MockCartRepository cart;

  setUpAll(() => registerFallbackValue(VideoEvent.view));

  setUp(() async {
    repo = MockVideosRepository();
    cart = MockCartRepository();
    when(() => repo.record(any(), any())).thenAnswer((_) async {});
    when(() => cart.add(any(), any())).thenAnswer((_) async => const Cart());
    await sl.reset();
    sl.registerSingleton<VideosRepository>(repo);
  });

  void pages(List<List<ShopVideo>> all) {
    when(
      () => repo.feed(
        since: any(named: 'since'),
        offset: any(named: 'offset'),
        first: any(named: 'first'),
      ),
    ).thenAnswer((i) async {
      final n = i.namedArguments[#offset] as int? ?? 0;
      return VideoPage(items: all[n], since: 's', nextOffset: n + 1 < all.length ? n + 1 : null);
    });
  }

  group('cubit', () {
    test('pages follow each other without duplicates, in the frozen order', () async {
      pages([
        [_video('a'), _video('b')],
        [_video('b'), _video('c')],
      ]);
      final cubit = VideoFeedCubit(repo);
      await cubit.load(first: 'a');
      expect(cubit.state.hasMore, isTrue);
      await cubit.loadMore();
      expect(cubit.state.items.map((v) => v.id), ['a', 'b', 'c']);
      expect(cubit.state.hasMore, isFalse);
      verify(() => repo.feed(since: 's', offset: 1, first: 'a')).called(1);
      await cubit.loadMore();
      verifyNever(() => repo.feed(since: 's', offset: 2, first: 'a'));
    });

    test('a like shows at once and is undone when the API refuses', () async {
      pages([
        [_video('a', likes: 4)],
      ]);
      final cubit = VideoFeedCubit(repo);
      await cubit.load();
      when(() => repo.like('a', liked: true)).thenAnswer((_) async => 9);
      final done = cubit.setLiked('a', true);
      expect(cubit.state.items.single.likeCount, 5);
      await done;
      expect(cubit.state.items.single.likeCount, 9);

      when(() => repo.like('a', liked: false)).thenThrow(const AppException.network());
      await cubit.setLiked('a', false);
      expect(cubit.state.items.single.liked, isTrue);
      expect(cubit.state.items.single.likeCount, 9);
    });

    test('each measure is sent once although the video loops', () async {
      final cubit = VideoFeedCubit(repo);
      await cubit.record('a', VideoEvent.view);
      await cubit.record('a', VideoEvent.view);
      verify(() => repo.record('a', VideoEvent.view)).called(1);
    });
  });

  test('reads the API format', () {
    final v = VideosRepositoryImpl.map({
      'id': 'a',
      'title': 'T',
      'media_url': '/m',
      'poster_url': '/p',
      'thumbnail_url': '/t',
      'width': 720,
      'height': 406,
      'duration_ms': 9400,
      'size_bytes': 10,
      'product': null,
      'for_my_vehicle': true,
      'liked': true,
      'like_count': 3,
    });
    expect(v.isPortrait, isFalse);
    expect(v.duration, const Duration(milliseconds: 9400));
    expect((v.forMyVehicle, v.liked, v.likeCount), (true, true, 3));
  });

  Future<GoRouter> pump(
    WidgetTester tester, {
    String location = Routes.videos,
    VideoAutoplay autoplay = VideoAutoplay.never,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool signedIn = true,
  }) async {
    final auth = AuthBloc(MockAuthRepository(), sessionEvents: SessionEvents());
    addTearDown(auth.close);
    if (signedIn) auth.add(const AuthLoggedIn(AppUser(id: 'u', username: 'u', fullName: 'U', role: 'client')));
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(path: Routes.home, builder: (_, _) => const Text('Accueil')),
        GoRoute(path: Routes.login, builder: (_, _) => const Text('Connexion')),
        GoRoute(path: Routes.videos, builder: (_, _) => const VideoFeedPage()),
        GoRoute(
          path: '${Routes.videos}/:id',
          builder: (_, s) => VideoFeedPage(firstId: s.pathParameters['id']),
        ),
        GoRoute(path: '/boutique/produits/:id', builder: (_, s) => Text('Fiche ${s.pathParameters['id']}')),
      ],
    );
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: auth),
          BlocProvider(create: (_) => CartBloc(cart)),
          BlocProvider(create: (_) => VideoAutoplayController.memory(autoplay)),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    return router;
  }

  Future<void> swipe(WidgetTester tester) async {
    await tester.flingFrom(const Offset(180, 500), const Offset(0, -350), 1500);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('swiping goes through the pages up to the end screen, which starts again', (tester) async {
    pages([
      [_video('a'), _video('b')],
      [_video('c')],
    ]);
    await pump(tester);
    expect(find.text('Vidéo a'), findsOneWidget);
    await swipe(tester);
    expect(find.text('Vidéo b').hitTestable(), findsOneWidget);
    await swipe(tester);
    expect(find.text('Vidéo c').hitTestable(), findsOneWidget);
    await swipe(tester);
    expect(find.text('Vous avez tout vu !').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Revoir depuis le début'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Vidéo a').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('without an account, a like asks to sign in and is not sent', (tester) async {
    pages([
      [_video('a')],
    ]);
    await pump(tester, signedIn: false);
    await tester.tap(find.byIcon(Icons.favorite_border_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Connexion'), findsOneWidget);
    verifyNever(() => repo.like(any(), liked: any(named: 'liked')));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('double tap likes and never unlikes, the heart button removes it', (tester) async {
    pages([
      [_video('a')],
    ]);
    when(() => repo.like('a', liked: any(named: 'liked')))
        .thenAnswer((i) async => i.namedArguments[#liked] == true ? 1 : 0);
    await pump(tester);
    for (var i = 0; i < 2; i++) {
      await tester.tapAt(const Offset(120, 250));
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(const Offset(120, 250));
      await tester.pump(const Duration(milliseconds: 900));
    }
    verify(() => repo.like('a', liked: true)).called(1);
    await tester.tap(find.byIcon(Icons.favorite_rounded).hitTestable());
    await tester.pump();
    verify(() => repo.like('a', liked: false)).called(1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the part is added to the cart without leaving, or opened', (tester) async {
    pages([
      [_video('a', product: _part, mine: true)],
    ]);
    final router = await pump(tester);
    expect(find.text('Pour votre véhicule'), findsOneWidget);
    await tester.tap(find.text('Ajouter'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    verify(() => cart.add('p1', 1)).called(1);
    verify(() => repo.record('a', VideoEvent.click)).called(1);
    expect(find.text('Vidéo a'), findsOneWidget);

    router.push(Routes.product('p1'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Fiche p1'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('data saver: nothing plays before a tap, the size is shown', (tester) async {
    pages([
      [_video('a')],
    ]);
    await pump(tester);
    expect(find.text('Lire la vidéo · 2,0 Mo'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    verifyNever(() => repo.record(any(), any()));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a shared link asks for that video first; closing goes home', (tester) async {
    pages([
      [_video('z'), _video('a')],
    ]);
    await pump(tester, location: Routes.video('z'));
    verify(() => repo.feed(first: 'z')).called(1);
    await tester.tap(find.byTooltip('Fermer les vidéos'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Accueil'), findsOneWidget);
  });

  testWidgets('offline: the error can be retried', (tester) async {
    when(() => repo.feed(first: any(named: 'first'))).thenThrow(const AppException.network());
    await pump(tester);
    pages([
      [_video('a')],
    ]);
    await tester.tap(find.text('Réessayer'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Vidéo a'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('small phone with large text does not overflow', (tester) async {
    pages([
      [_video('a', product: _part, mine: true)],
    ]);
    await pump(tester, size: const Size(320, 568), textScale: 1.6);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
