import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gocab_mobile/app/router/app_router.dart';
import 'package:gocab_mobile/app/router/routes.dart';
import 'package:gocab_mobile/features/account/domain/repositories/account_repository.dart';
import 'package:gocab_mobile/features/account/presentation/pages/change_password_page.dart';
import 'package:gocab_mobile/features/auth/presentation/guest.dart';
import 'package:gocab_mobile/features/cart/domain/repositories/cart_repository.dart';
import 'package:gocab_mobile/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:gocab_mobile/features/catalogue/domain/entities/product_query.dart';
import 'package:gocab_mobile/features/catalogue/domain/repositories/catalogue_repository.dart';
import 'package:gocab_mobile/features/location/presentation/bloc/location_cubit.dart';
import 'package:gocab_mobile/features/messaging/domain/repositories/messaging_repository.dart';
import 'package:gocab_mobile/features/messaging/presentation/bloc/unread_cubit.dart';
import 'package:gocab_mobile/features/notifications/presentation/bloc/notification_badge_cubit.dart';
import 'package:gocab_mobile/features/orders/domain/repositories/orders_repository.dart';
import 'package:gocab_mobile/features/statuses/domain/repositories/statuses_repository.dart';
import 'package:gocab_mobile/features/statuses/presentation/bloc/statuses_cubit.dart';
import 'package:gocab_mobile/features/videos/domain/repositories/videos_repository.dart';
import 'package:gocab_mobile/app/theme/app_theme.dart';
import 'package:gocab_mobile/core/di/injection.dart';
import 'package:gocab_mobile/core/error/app_exception.dart';
import 'package:gocab_mobile/core/network/session_events.dart';
import 'package:gocab_mobile/features/auth/domain/entities/app_user.dart';
import 'package:gocab_mobile/features/auth/domain/entities/phone_auth.dart';
import 'package:gocab_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:gocab_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:gocab_mobile/features/onboarding/domain/onboarding_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

class FakeOnboardingStore implements OnboardingStore {
  FakeOnboardingStore({this.seen = false});

  @override
  bool seen;

  @override
  Future<void> markSeen() async => seen = true;
}

void main() {
  group('routes', () {
    test('what a visitor can open', () {
      for (final p in [
        '/boutique',
        '/boutique?q=filtre',
        '/boutique/recherche?q=x',
        '/boutique/catalogue/b1/m1',
        '/boutique/produits/p1',
        '/boutique/statuts/s1',
        '/boutique/videos',
        '/boutique/videos/v1',
        '/boutique/panier',
        '/boutique/compte/parametres',
      ]) {
        expect(Routes.guestAllowed(p), isTrue, reason: p);
      }
      for (final p in [
        '/boutique/panier/validation',
        '/boutique/produits/p1/acheter?qte=1',
        '/boutique/commandes',
        '/boutique/commandes/o1',
        '/boutique/notifications',
        '/boutique/compte/garage',
        '/boutique/compte/supprimer',
        '/autre',
      ]) {
        expect(Routes.guestAllowed(p), isFalse, reason: p);
      }
    });
  });

  group('screens', _screens);
}

void _screens() {
  late MockAuthRepository repo;
  late FakeOnboardingStore store;
  late MockCatalogueRepository catalogue;
  late MockCartRepository cartRepo;
  late AuthBloc auth;
  late GoRouter router;

  setUpAll(() {
    registerFallbackValue(const ProductQuery());
    registerFallbackValue(OtpChannel.sms);
    registerFallbackValue(CustomerKind.particulier);
  });

  setUp(() async {
    await sl.reset();
    repo = MockAuthRepository();
    when(() => repo.restoreSession()).thenAnswer((_) async => null);
    sl
      ..registerSingleton<AuthRepository>(repo)
      ..registerSingleton<OnboardingStore>(store = FakeOnboardingStore())
      ..registerSingleton<CatalogueRepository>(catalogue = MockCatalogueRepository())
      ..registerSingleton<CartRepository>(cartRepo = MockCartRepository())
      ..registerSingleton<AccountRepository>(MockAccountRepository())
      ..registerSingleton<OrdersRepository>(MockOrdersRepository())
      ..registerSingleton<VideosRepository>(MockVideosRepository())
      ..registerSingleton<StatusesRepository>(MockStatusesRepository())
      ..registerSingleton<MessagingRepository>(MockMessagingRepository());
    // La boutique elle-même est testée ailleurs : ici, seul compte l'écran ouvert.
    when(() => catalogue.facets(forceRefresh: any(named: 'forceRefresh'))).thenThrow(const AppException('Hors ligne'));
    when(
      () => catalogue.products(
        any(),
        page: any(named: 'page'),
        limit: any(named: 'limit'),
      ),
    ).thenThrow(const AppException('Hors ligne'));
    when(() => sl<VideosRepository>().feed(limit: any(named: 'limit'))).thenThrow(const AppException('Hors ligne'));
    when(() => sl<AccountRepository>().profile()).thenThrow(const AppException('Hors ligne'));
    when(() => sl<MessagingRepository>().unreadCount()).thenAnswer((_) async => 0);
  });

  tearDown(() async {
    router.dispose();
    await auth.close();
    await sl.reset();
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    bool seen = false,
    Size size = const Size(390, 844),
    double text = 1,
    String at = '/boutique',
  }) async {
    store.seen = seen;
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    auth = AuthBloc(repo, sessionEvents: SessionEvents())..add(const AuthStarted());
    router = createRouter(auth, onboarding: store, initialLocation: at);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: auth),
          BlocProvider(create: (_) => CartBloc(cartRepo)),
          BlocProvider(create: (_) => UnreadCubit(sl())),
          BlocProvider(create: (_) => NotificationBadgeCubit(MockNotificationsRepository())),
          BlocProvider(create: (_) => LocationCubit(cartRepo, MockLocationStore(), MockPositionProvider())),
          BlocProvider(create: (_) => StatusesCubit(sl())),
        ],
        child: MediaQuery(
          data: MediaQueryData(size: size, textScaler: TextScaler.linear(text)),
          child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  String location() => router.routerDelegate.currentConfiguration.uri.toString();

  group('Onboarding', () {
    testWidgets('first launch without a session opens the presentation, then sign in', (tester) async {
      await pumpApp(tester);
      expect(location(), '/bienvenue');
      expect(find.text('La bonne pièce,\ndu premier coup'), findsOneWidget);
      expect(find.text('Passer'), findsOneWidget);

      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('Suivant'));
        await tester.pumpAndSettle();
      }
      expect(find.text('Livrée chez vous\nou à retirer'), findsOneWidget);
      expect(find.text('Commencer'), findsOneWidget);
      expect(find.text('Passer'), findsNothing);

      await tester.tap(find.textContaining('Déjà client'));
      await tester.pumpAndSettle();
      expect(store.seen, isTrue);
      expect(location(), '/login');
      expect(find.text('Votre numéro de téléphone'), findsOneWidget);
    });

    testWidgets('slides can be swiped and the last one opens the shop, without an account', (tester) async {
      await pumpApp(tester);
      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('Neuf ou occasion,\nprix clair en FCFA'), findsOneWidget);
      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('Orange\nMoney'), findsOneWidget);
      expect(find.text('Wave'), findsOneWidget);
      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Commencer'));
      await tester.pumpAndSettle();
      expect(location(), '/boutique');
      expect(store.seen, isTrue);
    });

    for (final link in ['/boutique/videos/v1', '/boutique/statuts/s1']) {
      testWidgets('a shared link to a hidden feature opens the shop: $link', (tester) async {
        await pumpApp(tester, seen: true, at: link);
        expect(location(), '/boutique');
      });
    }

    testWidgets('« Passer » jumps to the last screen; « Déjà client » signs in from any screen', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.text('Passer'));
      await tester.pumpAndSettle();
      expect(find.text('Commencer'), findsOneWidget);
      expect(store.seen, isFalse);
      expect(location(), '/bienvenue');
      await tester.tap(find.textContaining('Déjà client'));
      await tester.pumpAndSettle();
      expect(location(), '/login');
      expect(store.seen, isTrue);
    });

    testWidgets('« Déjà client » on the first screen', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.textContaining('Déjà client'));
      await tester.pumpAndSettle();
      expect(location(), '/login');
    });

    testWidgets('a shared link survives the presentation and the sign in', (tester) async {
      await pumpApp(tester);
      router.go('/boutique/produits/p1');
      await tester.pumpAndSettle();
      expect(location(), '/bienvenue?from=%2Fboutique%2Fproduits%2Fp1');
      await tester.tap(find.textContaining('Déjà client'));
      await tester.pumpAndSettle();
      expect(location(), '/login?from=%2Fboutique%2Fproduits%2Fp1');
    });

    testWidgets('already seen: opens the shop', (tester) async {
      await pumpApp(tester, seen: true);
      expect(location(), '/boutique');
    });

    for (final s in [const Size(360, 640), const Size(320, 568)]) {
      testWidgets('no overflow on ${s.width.toInt()}×${s.height.toInt()} with large text', (tester) async {
        await pumpApp(tester, size: s, text: 1.3);
        for (var i = 0; i < 3; i++) {
          expect(tester.takeException(), isNull);
          await tester.tap(find.text('Suivant'));
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        await tester.tap(find.textContaining('Déjà client'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Without an account', () {
    const user = AppUser(id: 'u1', username: 'awa', fullName: 'Awa', role: 'client');
    const login = 'Votre numéro de téléphone';

    Future<void> signIn(WidgetTester tester) async {
      auth.add(const AuthLoggedIn(user));
      await tester.pumpAndSettle();
    }

    testWidgets('messages and account invite to sign in, then show their content in place', (tester) async {
      await pumpApp(tester, seen: true, at: '/boutique/messages');
      expect(find.text('Une question sur une pièce ?'), findsOneWidget);
      await tester.tap(find.text('Se connecter ou créer un compte'));
      await tester.pumpAndSettle();
      expect(find.text(login), findsOneWidget);
      await tester.tap(find.byTooltip('Continuer sans compte'));
      await tester.pumpAndSettle();
      expect(find.text(login), findsNothing);
      expect(find.text('Une question sur une pièce ?'), findsOneWidget);
    });

    testWidgets('signing in over a screen comes back to it', (tester) async {
      await pumpApp(tester, seen: true);
      final result = ensureSignedIn(tester.element(find.byType(NavigationBar)));
      await tester.pumpAndSettle();
      expect(find.text(login), findsOneWidget);
      await signIn(tester);
      // Le `push` doit rendre la main, sinon « Commander » ne reprend jamais.
      expect(await result.timeout(Duration.zero, onTimeout: () => false), isTrue);
      expect(find.text(login), findsNothing);
      expect(location(), '/boutique');
    });

    testWidgets('a page kept for clients opens after signing in, with the shop behind', (tester) async {
      await pumpApp(tester, seen: true);
      router.push('/boutique/compte/securite');
      await tester.pumpAndSettle();
      expect(find.text(login), findsOneWidget);
      await signIn(tester);
      expect(find.text(login), findsNothing);
      expect(find.byType(ChangePasswordPage), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      expect(find.byType(ChangePasswordPage), findsNothing);
      expect(location(), '/boutique');
    });

    testWidgets('a link to a client page: sign in, or go to the shop', (tester) async {
      await pumpApp(tester, seen: true, at: '/boutique/compte/securite');
      expect(location(), '/login?from=%2Fboutique%2Fcompte%2Fsecurite');
      await tester.tap(find.byTooltip('Continuer sans compte'));
      await tester.pumpAndSettle();
      expect(location(), '/boutique');
    });

    testWidgets('a link to a client page opens once signed in', (tester) async {
      await pumpApp(tester, seen: true, at: '/boutique/compte/securite');
      await signIn(tester);
      expect(find.byType(ChangePasswordPage), findsOneWidget);
    });
  });

  group('Phone sign-in page', () {
    const challenge = OtpChallenge(
      phone: '+2250758123456',
      displayPhone: '07 58 12 34 56',
      operator: 'Orange',
      channel: OtpChannel.sms,
      expiresIn: Duration(minutes: 5),
      resendIn: Duration(seconds: 45),
      debugCode: '482013',
    );

    testWidgets('formats the number, shows the operator and the guarantees', (tester) async {
      await pumpApp(tester, at: '/login', seen: true);
      expect(find.text('Votre numéro de téléphone'), findsOneWidget);
      expect(find.text('+225'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '0758123456');
      await tester.pump();
      expect(find.text('07 58 12 34 56'), findsOneWidget);
      expect(find.text('Numéro Orange'), findsOneWidget);
      expect(find.textContaining('Compatibilité'), findsOneWidget);
      expect(find.textContaining('conditions de vente'), findsOneWidget);
    });

    testWidgets('invalid number: inline message, no code sent', (tester) async {
      await pumpApp(tester, at: '/login', seen: true);
      await tester.enterText(find.byType(TextField), '0211223344');
      await tester.tap(find.text('Recevoir le code'));
      await tester.pump();
      expect(find.text('Un numéro mobile commence par 07, 05 ou 01.'), findsOneWidget);
      verifyNever(
        () => repo.requestOtp(
          phone: any(named: 'phone'),
          channel: any(named: 'channel'),
        ),
      );
    });

    testWidgets('known number: code by SMS, typed, and the session opens', (tester) async {
      when(() => repo.requestOtp(phone: '0758123456', channel: OtpChannel.sms)).thenAnswer((_) async => challenge);
      when(() => repo.verifyOtp(phone: '+2250758123456', code: '482013'))
          .thenAnswer((_) => Completer<OtpOutcome>().future);
      await pumpApp(tester, at: '/login', seen: true);
      await tester.enterText(find.byType(TextField), '07 58 12 34 56');
      expect(find.text('Vous recevrez un code par SMS.'), findsOneWidget);
      expect(find.text('WhatsApp'), findsNothing); // Orange n'envoie que des SMS
      await tester.tap(find.text('Recevoir le code'));
      await tester.pumpAndSettle();
      expect(find.text('Entrez le code reçu'), findsOneWidget);
      expect(find.textContaining('par WhatsApp'), findsNothing);
      expect(find.textContaining('07 58 12 34 56'), findsWidgets);
      expect(find.text('Mode test : code 482013'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '482013');
      await tester.pump();
      verify(() => repo.verifyOtp(phone: '+2250758123456', code: '482013')).called(1);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('new number: profile step creates the account', (tester) async {
      when(() => repo.requestOtp(phone: '0599999901', channel: OtpChannel.sms)).thenAnswer((_) async => challenge);
      when(
        () => repo.verifyOtp(
          phone: any(named: 'phone'),
          code: '111111',
        ),
      ).thenAnswer((_) async => const OtpProfileRequired('signup'));
      when(() => repo.completeSignup(signupToken: 'signup', name: 'Garage du Plateau', kind: CustomerKind.mecanicien))
          .thenAnswer((_) => Completer<AppUser>().future);
      await pumpApp(tester, at: '/login', seen: true);
      await tester.enterText(find.byType(TextField), '0599999901');
      await tester.tap(find.text('Recevoir le code'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '111111');
      await tester.pumpAndSettle();
      expect(find.text('Bienvenue sur Kickas'), findsOneWidget);
      expect(find.textContaining('Numéro vérifié'), findsOneWidget);
      await tester.tap(find.text('Créer mon compte'));
      await tester.pump();
      expect(find.text('Indiquez votre nom (2 caractères au moins).'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Garage du Plateau');
      await tester.tap(find.text('Mécanicien'));
      await tester.tap(find.text('Créer mon compte'));
      await tester.pump();
      verify(() => repo.completeSignup(signupToken: 'signup', name: 'Garage du Plateau', kind: CustomerKind.mecanicien))
          .called(1);
    });

    testWidgets('wrong code: error shown, « Modifier le numéro » goes back', (tester) async {
      when(
        () => repo.requestOtp(
          phone: any(named: 'phone'),
          channel: any(named: 'channel'),
        ),
      ).thenAnswer((_) async => challenge);
      when(
        () => repo.verifyOtp(
          phone: any(named: 'phone'),
          code: any(named: 'code'),
        ),
      ).thenThrow(const AppException('Code incorrect. Il vous reste 4 essais.', statusCode: 422));
      await pumpApp(tester, at: '/login', seen: true);
      await tester.enterText(find.byType(TextField), '0758123456');
      await tester.tap(find.text('Recevoir le code'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '000000');
      await tester.pump();
      await tester.pump();
      expect(find.text('Code incorrect. Il vous reste 4 essais.'), findsOneWidget);
      expect(find.textContaining('Renvoyer le code dans'), findsOneWidget);
      await tester.tap(find.text('Modifier le numéro'));
      await tester.pumpAndSettle();
      expect(find.text('Votre numéro de téléphone'), findsOneWidget);
      expect(find.text('07 58 12 34 56'), findsOneWidget);
    });

    testWidgets('« /inscription » opens the same screen', (tester) async {
      await pumpApp(tester, at: '/login', seen: true);
      router.go('/inscription');
      await tester.pumpAndSettle();
      expect(find.text('Votre numéro de téléphone'), findsOneWidget);
    });

    for (final size in [const Size(320, 568), const Size(360, 640)]) {
      testWidgets('no overflow at ${size.width.toInt()} px with large text, on every step', (tester) async {
        when(
          () => repo.requestOtp(
            phone: any(named: 'phone'),
            channel: any(named: 'channel'),
          ),
        ).thenAnswer((_) async => challenge);
        when(
          () => repo.verifyOtp(
            phone: any(named: 'phone'),
            code: any(named: 'code'),
          ),
        ).thenAnswer((_) async => const OtpProfileRequired('signup'));
        await pumpApp(tester, at: '/login', seen: true, size: size, text: 1.3);
        expect(tester.takeException(), isNull);
        await tester.enterText(find.byType(TextField), '0758123456');
        await tester.tap(find.text('Recevoir le code'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.enterText(find.byType(TextField), '123456');
        await tester.pumpAndSettle();
        expect(find.text('Bienvenue sur Kickas'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
