import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/core/media/video_autoplay.dart';
import 'package:gocab_mobile/app/theme/theme_controller.dart';
import 'package:gocab_mobile/core/bloc/action_cubit.dart';
import 'package:gocab_mobile/core/bloc/load_status.dart';
import 'package:gocab_mobile/core/di/injection.dart';
import 'package:gocab_mobile/core/error/app_exception.dart';
import 'package:gocab_mobile/core/network/session_events.dart';
import 'package:gocab_mobile/core/utils/formatters.dart';
import 'package:gocab_mobile/features/account/domain/entities/account_inputs.dart';
import 'package:gocab_mobile/features/account/domain/entities/profile.dart';
import 'package:gocab_mobile/features/account/domain/repositories/account_repository.dart';
import 'package:gocab_mobile/features/account/presentation/bloc/account_cubit.dart';
import 'package:gocab_mobile/features/account/presentation/bloc/collection_cubit.dart';
import 'package:gocab_mobile/features/account/presentation/pages/account_page.dart';
import 'package:gocab_mobile/features/account/presentation/pages/address_form_page.dart';
import 'package:gocab_mobile/features/account/presentation/pages/delete_account_page.dart';
import 'package:gocab_mobile/features/location/domain/location_services.dart';
import 'package:gocab_mobile/shared/device/contact_picker.dart';
import 'package:gocab_mobile/features/account/presentation/pages/profile_page.dart';
import 'package:gocab_mobile/features/account/presentation/pages/settings_page.dart';
import 'package:gocab_mobile/features/orders/data/models/order_mapper.dart';
import 'package:gocab_mobile/features/orders/domain/entities/order.dart';
import 'package:gocab_mobile/features/orders/domain/repositories/orders_repository.dart';
import 'package:gocab_mobile/core/utils/paged.dart';
import 'package:gocab_mobile/shared/widgets/qr_matrix.dart';
import 'package:gocab_mobile/features/auth/domain/entities/app_user.dart';
import 'package:gocab_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:gocab_mobile/features/cart/domain/entities/checkout.dart';
import 'package:gocab_mobile/features/messaging/presentation/bloc/unread_cubit.dart';
import 'package:gocab_mobile/features/notifications/presentation/bloc/notification_badge_cubit.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../helpers/mocks.dart';

const _profile = Profile(
  userId: 'u',
  username: 'awa',
  fullName: 'Awa Koné',
  clientName: 'Garage Koné',
  phone: '0707070707',
  email: 'awa@example.com',
  stats: ProfileStats(ordersTotal: 5, ordersInProgress: 2, totalSpent: 153000, unreadMessages: 1),
);
const _vehicle = Vehicle(
  id: 'v1',
  vehicleModelId: 'm',
  brandId: 'b',
  brandName: 'CHERY',
  modelName: 'Tiggo 2',
  isDefault: true,
);
const _address = DeliveryAddress(
  id: 'a1',
  label: 'Maison',
  recipient: 'Awa',
  phone: '07',
  city: 'Abidjan',
  area: 'Cocody',
  isDefault: true,
);

/// Grille de QR factice (le dessin ne dépend pas du contenu).
final _modules = List.generate(21, (r) => List.generate(21, (c) => (r * c) % 3 == 0 ? '1' : '0').join());
final _ready = Order(
  id: 'o1',
  orderNumber: 'CMD-2026-0042',
  status: OrderStatus.ready,
  isPickup: true,
  pickupPointName: 'Agence Adjamé',
  pickupCode: 'AB3K9P',
  pickupQr: PickupQr(payload: 'KICKAS-RETRAIT:CMD-2026-0042:AB3K9P', modules: _modules),
);
const _delivered = Order(id: 'o2', orderNumber: 'CMD-2026-0041', status: OrderStatus.ready, pickupCode: 'ZZZZZZ');

class _FakeContacts implements ContactPicker {
  _FakeContacts(this.result);

  final PickedContact? result;

  @override
  Future<PickedContact?> pick() async => result;
}

void main() {
  late MockAccountRepository repo;
  late MockOrdersRepository orders;

  setUpAll(() {
    registerFallbackValue(const VehicleInput());
    registerFallbackValue(const AddressInput(label: '', recipient: '', phone: '', area: ''));
  });

  setUp(() {
    repo = MockAccountRepository();
    when(() => repo.profile()).thenAnswer((_) async => _profile);
    when(() => repo.vehicles()).thenAnswer((_) async => const [_vehicle]);
    when(() => repo.addresses()).thenAnswer((_) async => const [_address]);
    orders = MockOrdersRepository();
    when(() => orders.list(limit: any(named: 'limit')))
        .thenAnswer((_) async => Paged(items: [_ready, _delivered], total: 2, page: 1, pages: 1));
  });

  group('inputs', () {
    test('a catalogue vehicle sends its model, not free brand/model; blanks become null', () {
      const v = VehicleInput(vehicleModelId: 'm', customBrand: 'X', plate: ' ab-12 ', vin: '', engine: '  ');
      expect(v.toJson(), containsPair('vehicle_model_id', 'm'));
      expect(v.toJson()['custom_brand'], isNull);
      expect(v.toJson()['plate'], 'AB-12');
      expect(v.toJson()['vin'], isNull);
      expect(v.toJson()['engine'], isNull);
    });

    test('a vehicle outside the catalogue sends brand and model as typed', () {
      const v = VehicleInput(customBrand: ' Zotye ', customModel: 'T600');
      expect(v.toJson(), allOf(containsPair('custom_brand', 'Zotye'), containsPair('custom_model', 'T600')));
    });

    test('profile update clears an emptied e-mail', () {
      const u = ProfileUpdate(fullName: ' Awa ', phone: '07 07', email: '');
      expect(u.toJson(), {'full_name': 'Awa', 'phone': '07 07', 'email': null, 'address': null});
    });

    test('a picked contact number is brought back to the 10 Ivorian digits', () {
      expect(normalizePhone('+225 07 58 12 34 56'), '07 58 12 34 56');
      expect(normalizePhone('00225 0558123456'), '05 58 12 34 56');
      expect(normalizePhone('0158123456'), '01 58 12 34 56');
      expect(normalizePhone(' +33  6 12 34 56 78 '), '+33 6 12 34 56 78', reason: 'foreign numbers kept');
    });

    test('support phone is grouped by two digits', () {
      expect(Fmt.phone('+2250798433927'), '+225 07 98 43 39 27');
      expect(Fmt.phone('0798'), '0798');
    });
  });

  group('ActionCubit', () {
    test('runs once at a time and keeps the server message on failure', () async {
      final cubit = ActionCubit<int>();
      final first = cubit.run(() async => 1);
      expect(await cubit.run(() async => 2), isFalse, reason: 'double tap ignored');
      expect(await first, isTrue);
      expect(cubit.state.result, 1);
      expect(await cubit.run(() => throw const AppException('Mot de passe incorrect.')), isFalse);
      expect(cubit.state.status, ActionStatus.failed);
      expect(cubit.state.error, 'Mot de passe incorrect.');
    });
  });

  group('AccountCubit', () {
    blocTest<AccountCubit, AccountState>(
      'loads profile, garage and addresses',
      build: () => AccountCubit(repo),
      act: (c) => c.load(),
      verify: (c) {
        expect(c.state.profile, _profile);
        expect(c.state.defaultVehicle, _vehicle);
        expect(c.state.defaultAddress, _address);
      },
    );

    blocTest<AccountCubit, AccountState>(
      'keeps only orders ready at a pickup point, for their QR code',
      build: () => AccountCubit(repo, orders),
      act: (c) => c.load(),
      verify: (c) => expect(c.state.pickups, [_ready]),
    );

    blocTest<AccountCubit, AccountState>(
      'orders failing to load do not block the account',
      setUp: () => when(() => orders.list(limit: any(named: 'limit'))).thenThrow(const AppException.network()),
      build: () => AccountCubit(repo, orders),
      act: (c) => c.load(),
      verify: (c) {
        expect(c.state.status, LoadStatus.success);
        expect(c.state.profile, _profile);
        expect(c.state.pickups, isEmpty);
      },
    );

    test('the API pickup QR is read from the order', () {
      final o = OrderMapper.order({
        'id': 'o',
        'order_number': 'CMD-1',
        'status': 'ready',
        'fulfillment': 'pickup',
        'pickup_code': 'AB3K9P',
        'pickup_qr': {
          'payload': 'KICKAS-RETRAIT:CMD-1:AB3K9P',
          'modules': ['101', '010', '101'],
        },
      });
      expect(o.pickupQr?.payload, 'KICKAS-RETRAIT:CMD-1:AB3K9P');
      expect(o.pickupQr?.modules, ['101', '010', '101']);
      expect(OrderMapper.order({'id': 'o', 'order_number': 'CMD-1', 'status': 'pending'}).pickupQr, isNull);
    });

    blocTest<AccountCubit, AccountState>(
      'a failed photo upload keeps the profile and reports the error',
      setUp: () => when(() => repo.uploadAvatar(any())).thenThrow(const AppException('Image illisible.')),
      build: () => AccountCubit(repo),
      act: (c) async {
        await c.load();
        await c.setAvatar('/tmp/x.jpg');
      },
      verify: (c) {
        expect(c.state.profile, _profile);
        expect(c.state.avatarBusy, isFalse);
        expect(c.state.error, 'Image illisible.');
      },
    );
  });

  group('GarageCubit', () {
    blocTest<GarageCubit, CollectionState<Vehicle>>(
      'deleting returns the updated list',
      setUp: () => when(() => repo.deleteVehicle('v1')).thenAnswer((_) async => const []),
      build: () => GarageCubit(repo),
      act: (c) async {
        await c.load();
        await c.delete('v1');
      },
      verify: (c) {
        expect(c.state.items, isEmpty);
        expect(c.state.busyId, isNull);
      },
    );

    blocTest<GarageCubit, CollectionState<Vehicle>>(
      'a failed update keeps the list',
      setUp: () => when(() => repo.setDefaultVehicle(any())).thenThrow(const AppException.network()),
      build: () => GarageCubit(repo),
      act: (c) async {
        await c.load();
        await c.setDefault('v1');
      },
      verify: (c) {
        expect(c.state.items, const [_vehicle]);
        expect(c.state.status, LoadStatus.success);
        expect(c.state.error, isNotNull);
      },
    );
  });

  group('pages', () {
    late AuthBloc auth;

    Future<void> pump(WidgetTester tester, Widget page, {double textScale = 1}) async {
      PackageInfo.setMockInitialValues(
        appName: 'Kickas',
        packageName: 'ci.gocab',
        version: '1.0.0',
        buildNumber: '7',
        buildSignature: '',
      );
      await sl.reset();
      sl.registerSingleton<AccountRepository>(repo);
      sl.registerSingleton<OrdersRepository>(orders);
      final authRepo = MockAuthRepository();
      when(authRepo.logout).thenAnswer((_) async {});
      auth = AuthBloc(authRepo, sessionEvents: SessionEvents())
        ..add(const AuthLoggedIn(AppUser(id: 'u', username: 'awa', fullName: 'Awa Koné', role: 'client')));
      final notifications = MockNotificationsRepository();
      when(() => notifications.unreadCount()).thenAnswer((_) async => 4);
      final badge = NotificationBadgeCubit(notifications);
      await badge.refresh();
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: auth),
            BlocProvider.value(value: badge),
            BlocProvider(create: (_) => UnreadCubit(MockMessagingRepository())),
            BlocProvider(create: (_) => ThemeController.memory()),
            BlocProvider(create: (_) => VideoAutoplayController.memory()),
          ],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: page,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('account shows the name, the purchases, the pickup QR code and the shortcuts', (tester) async {
      await pump(tester, const AccountPage());
      expect(find.text('Awa Koné'), findsOneWidget);
      expect(find.text('Commandes en cours'), findsOneWidget);
      expect(find.text('Suivre'), findsOneWidget);
      expect(find.text('5 commandes'), findsOneWidget);
      expect(find.text('À retirer : 1'), findsOneWidget);
      expect(find.textContaining('CMD-2026-0042 · Agence Adjamé'), findsOneWidget);
      expect(find.byType(QrMatrix), findsOneWidget, reason: 'only the pickup order has a QR code');
      expect(find.textContaining('1 véhicule · Chery Tiggo 2'), findsOneWidget); // marque en casse normale
      expect(find.textContaining('Maison · Cocody, Abidjan'), findsOneWidget);
      await tester.dragUntilVisible(find.text('WhatsApp'), find.byType(ListView), const Offset(0, -300));
      expect(find.text('Kickas · version 1.0.0 (7)\nUn produit de DFG Group'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a tap on the pickup row shows the QR code full screen', (tester) async {
      await pump(tester, const AccountPage());
      await tester.tap(find.byType(QrMatrix));
      await tester.pumpAndSettle();
      expect(find.text('Retrait · CMD-2026-0042'), findsOneWidget);
      expect(find.text('AB3K9P'), findsOneWidget);
      expect(find.byType(QrMatrix), findsOneWidget);
    });

    testWidgets('profile shows the person and leads to info, pro account and settings', (tester) async {
      await pump(tester, const ProfilePage());
      expect(find.text('Awa Koné'), findsOneWidget);
      expect(find.text('Garage Koné'), findsOneWidget);
      expect(find.text('0707070707'), findsOneWidget);
      for (final label in ['Mes infos', 'Compte pro', 'Paramètres']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('settings hold security, legal pages and sign-out with confirmation', (tester) async {
      await pump(tester, const SettingsPage());
      expect(find.text('Identifiant : awa'), findsOneWidget);
      await tester.dragUntilVisible(find.text('En Wi-Fi seulement'), find.byType(ListView), const Offset(0, -200));
      await tester.tap(find.text('En Wi-Fi seulement'));
      await tester.pump();
      expect(find.byIcon(Icons.radio_button_checked_rounded), findsOneWidget);
      await tester.dragUntilVisible(find.text('Français'), find.byType(ListView), const Offset(0, -200));
      await tester.dragUntilVisible(find.text('1.0.0 (7)'), find.byType(ListView), const Offset(0, -200));
      expect(find.text('Politique de confidentialité'), findsOneWidget);
      await tester.dragUntilVisible(find.text('Supprimer mon compte'), find.byType(ListView), const Offset(0, -200));
      await tester.tap(find.text('Se déconnecter'));
      await tester.pumpAndSettle();
      expect(find.text('Se déconnecter ?'), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('the recipient can be picked from the phone contacts', (tester) async {
      await pump(tester, const AddressFormPage());
      sl.registerSingleton<ContactPicker>(
        _FakeContacts(const PickedContact(name: 'Mamadou Traoré', phone: '05 58 12 34 56')),
      );
      await tester.tap(find.text('Mes contacts'));
      await tester.pumpAndSettle();
      expect(find.text('Mamadou Traoré'), findsOneWidget);
      expect(find.text('05 58 12 34 56'), findsOneWidget);
    });

    testWidgets('cancelling the contact picker keeps what was typed', (tester) async {
      await pump(tester, const AddressFormPage(recipient: 'Awa', phone: '0707070707'));
      sl.registerSingleton<ContactPicker>(_FakeContacts(null));
      await tester.tap(find.text('Mes contacts'));
      await tester.pumpAndSettle();
      expect(find.text('Awa'), findsOneWidget);
      expect(find.text('0707070707'), findsOneWidget);
    });

    testWidgets('« Ma position » fills the commune from the phone location', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await pump(tester, const AddressFormPage());
      final position = MockPositionProvider();
      when(position.current).thenAnswer((_) async => (lat: 5.3600, lng: -3.9800));
      sl.registerSingleton<PositionProvider>(position);
      await tester.tap(find.text('Ma position'));
      await tester.pumpAndSettle();
      expect(find.text('Cocody'), findsOneWidget);
      expect(find.text('Commune trouvée : Cocody.'), findsOneWidget);
    });

    testWidgets('no overflow on a small phone with large text', (tester) async {
      tester.view.physicalSize = const Size(360 * 3, 690 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      for (final page in const [AccountPage(), ProfilePage(), SettingsPage()]) {
        await pump(tester, page, textScale: 1.3);
        await tester.drag(find.byType(ListView), const Offset(0, -2500));
        await tester.pumpAndSettle();
        final error = tester.takeException();

        expect(error, isNull, reason: '$page');
      }
    });

    testWidgets('deleting the account needs consent and the password, then signs out with a message', (tester) async {
      when(() => repo.deleteAccount('mauvais')).thenThrow(const AppException('Mot de passe incorrect.'));
      when(() => repo.deleteAccount('bon')).thenAnswer((_) async {});
      await pump(tester, const DeleteAccountPage());

      final button = find.widgetWithText(FilledButton, 'Supprimer mon compte');
      expect(tester.widget<FilledButton>(button).onPressed, isNull, reason: 'disabled until consent');
      await tester.scrollUntilVisible(find.byType(TextFormField), 200);
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();

      await tester.enterText(find.byType(TextFormField), 'mauvais');
      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
      await tester.pumpAndSettle();
      expect(find.text('Mot de passe incorrect.'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'bon');
      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
      await tester.pumpAndSettle();
      verify(() => repo.deleteAccount('bon')).called(1);
      expect(auth.state.message, 'Votre compte a été supprimé.');
    });
  });
}
