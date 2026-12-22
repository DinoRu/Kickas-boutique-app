import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:gocab_mobile/app/router/routes.dart';
import 'package:gocab_mobile/core/di/injection.dart';
import 'package:gocab_mobile/core/network/session_events.dart';
import 'package:gocab_mobile/features/auth/domain/entities/app_user.dart';
import 'package:gocab_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:gocab_mobile/features/auth/presentation/guest.dart';
import 'package:gocab_mobile/features/cart/domain/entities/cart.dart';
import 'package:gocab_mobile/features/cart/domain/repositories/cart_repository.dart';
import 'package:gocab_mobile/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:gocab_mobile/features/cart/presentation/pages/cart_page.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/mocks.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/core/error/app_exception.dart';
import 'package:gocab_mobile/core/network/api_client.dart';
import 'package:gocab_mobile/core/storage/token_storage.dart';
import 'package:gocab_mobile/features/cart/data/datasources/cart_remote_data_source.dart';
import 'package:gocab_mobile/features/cart/data/repositories/cart_repository_impl.dart';
import 'package:gocab_mobile/features/cart/domain/guest_cart_store.dart';
import 'package:mocktail/mocktail.dart';

class MockRemote extends Mock implements CartRemoteDataSource {}

class FakeTokens implements TokenStorage {
  AuthTokens? tokens;

  @override
  Future<AuthTokens?> read() async => tokens;

  @override
  Future<void> write(AuthTokens t) async => tokens = t;

  @override
  Future<void> clear() async => tokens = null;
}

class FakeGuestCart implements GuestCartStore {
  Map<String, int> lines = {};

  @override
  Future<Map<String, int>> read() async => {...lines};

  @override
  Future<void> write(Map<String, int> l) async => lines = {...l};
}

/// Réponse du serveur : « gone » n'existe plus, plus de 5 pièces est refusé.
Json serverCart(Map<String, int> lines) {
  final kept = {...lines}..remove('gone');
  return {
    'lines': [
      for (final l in kept.entries)
        {
          'item_id': l.key,
          'reference': l.key,
          'designation': 'Pièce ${l.key}',
          'thumbnail_url': null,
          'unit_price': '1000',
          'unit_price_ttc': '1180',
          'quantity': l.value,
          'line_total': '${1000 * l.value}',
          'line_total_ttc': '${1180 * l.value}',
          'stock_quantity': 5,
          'delivery_days': 1,
          'available': l.value <= 5,
          'issue': l.value <= 5 ? null : 'Pré-commande limitée.',
        },
    ],
    'item_count': kept.values.fold(0, (a, b) => a + b),
    'total_ht': '0',
    'vat': '0',
    'total_ttc': '0',
    'estimated_delivery_days': 1,
    'can_checkout': true,
  };
}

/// Écran panier + connexion simulée, pour suivre « Commander » d'un visiteur.
Future<GoRouter> _pumpCart(WidgetTester tester, {required Cart afterSignIn}) async {
  final repo = MockCartRepository();
  const line = CartLine(
    itemId: 'p1',
    reference: 'R',
    designation: 'Filtre',
    unitPrice: 1000,
    quantity: 1,
    lineTotal: 1000,
    stockQuantity: 5,
  );
  const guest = Cart(lines: [line], itemCount: 1, totalTtc: 1000, canCheckout: true);
  final auth = AuthBloc(MockAuthRepository(), sessionEvents: SessionEvents());
  addTearDown(auth.close);
  when(repo.fetch).thenAnswer((_) async => auth.state.status == AuthStatus.authenticated ? afterSignIn : guest);
  when(repo.addresses).thenAnswer((_) async => const []);
  await sl.reset();
  addTearDown(sl.reset);
  sl.registerSingleton<CartRepository>(repo);
  final router = GoRouter(
    initialLocation: Routes.cart,
    routes: [
      GoRoute(
        path: Routes.cart,
        builder: (_, _) => const SessionScope(child: CartPage()),
      ),
      GoRoute(
        path: Routes.checkout,
        builder: (_, _) => const Scaffold(body: Text('Validation')),
      ),
      GoRoute(
        path: Routes.login,
        builder: (context, _) => TextButton(
          onPressed: () {
            auth.add(const AuthLoggedIn(AppUser(id: 'u', username: 'u', fullName: 'U', role: 'client')));
            context.pop();
          },
          child: const Text('Connexion'),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider.value(value: auth),
        BlocProvider(create: (_) => CartBloc(repo)..add(const CartLoaded())),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.textContaining('Commander'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Connexion'));
  await tester.pumpAndSettle();
  return router;
}

void main() {
  const chosen = CartLine(
    itemId: 'p1',
    reference: 'R',
    designation: 'Filtre',
    unitPrice: 1000,
    quantity: 1,
    lineTotal: 1000,
    stockQuantity: 5,
  );
  const old = CartLine(
    itemId: 'old',
    reference: 'O',
    designation: 'Ancienne',
    unitPrice: 9,
    quantity: 1,
    lineTotal: 9,
    stockQuantity: 5,
  );

  setUpAll(() => initializeDateFormatting('fr_FR'));

  testWidgets('« Commander » signs in, then goes straight to checkout', (tester) async {
    await _pumpCart(tester, afterSignIn: const Cart(lines: [chosen], itemCount: 1, totalTtc: 1000, canCheckout: true));
    expect(find.text('Validation'), findsOneWidget);
  });

  testWidgets('the account already had parts: the full cart is shown first', (tester) async {
    await _pumpCart(
      tester,
      afterSignIn: const Cart(lines: [old, chosen], itemCount: 2, totalTtc: 1009, canCheckout: true),
    );
    expect(find.text('Validation'), findsNothing);
    expect(find.text('Ancienne'), findsOneWidget);
    expect(find.textContaining('vérifiez avant de commander'), findsOneWidget);
  });

  late MockRemote remote;
  late FakeTokens tokens;
  late FakeGuestCart store;
  late CartRepositoryImpl repo;
  const session = AuthTokens(accessToken: 'a', refreshToken: 'r');

  setUp(() {
    remote = MockRemote();
    tokens = FakeTokens();
    store = FakeGuestCart();
    repo = CartRepositoryImpl(remote, tokens, store);
    when(() => remote.preview(any()))
        .thenAnswer((i) async => serverCart(i.positionalArguments.first as Map<String, int>));
  });

  test('without an account: add, change and remove stay on the phone', () async {
    await repo.add('p1', 1);
    await repo.add('p1', 2);
    final cart = await repo.add('p2', 1);
    expect(store.lines, {'p1': 3, 'p2': 1});
    expect(cart.itemCount, 4);
    await repo.setQuantity('p1', 2);
    await repo.remove('p2');
    expect(store.lines, {'p1': 2});
    verifyNever(() => remote.add(any(), any()));
    verifyNever(() => remote.fetch());
  });

  test('a refused quantity is not kept, a deleted part disappears', () async {
    await repo.add('p1', 5);
    await expectLater(repo.add('p1', 1), throwsA(isA<AppException>()));
    expect(store.lines, {'p1': 5});
    await expectLater(repo.add('gone', 1), throwsA(isA<AppException>()));
    store.lines = {'gone': 1, 'p1': 2};
    expect((await repo.fetch()).lines.single.itemId, 'p1');
    expect(store.lines, {'p1': 2});
  });

  test('after sign in the guest cart joins the account, once', () async {
    store.lines = {'p1': 2};
    tokens.tokens = session;
    when(() => remote.merge(any())).thenAnswer((_) async => serverCart({'p1': 2, 'old': 1}));
    when(() => remote.fetch()).thenAnswer((_) async => serverCart({'p1': 2, 'old': 1}));
    expect((await repo.fetch()).lines, hasLength(2));
    expect(store.lines, isEmpty);
    await repo.fetch();
    verify(() => remote.merge({'p1': 2})).called(1);
    verify(() => remote.fetch()).called(1);
  });

  test('merge failing: the account cart shows and nothing is lost', () async {
    store.lines = {'p1': 2};
    tokens.tokens = session;
    when(() => remote.merge(any())).thenThrow(const AppException.unknown());
    when(() => remote.fetch()).thenAnswer((_) async => serverCart({}));
    expect((await repo.fetch()).isEmpty, isTrue);
    expect(store.lines, {'p1': 2});
  });
}
