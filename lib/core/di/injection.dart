import '../../features/catalogue/data/local/prefs_recent_searches.dart';
import '../../features/catalogue/domain/search/recent_searches.dart';
import '../../app/theme/theme_controller.dart';
import '../../features/onboarding/data/prefs_onboarding_store.dart';
import '../../features/onboarding/domain/onboarding_store.dart';

import 'package:get_it/get_it.dart';

import '../../features/account/data/datasources/account_remote_data_source.dart';
import '../../features/account/data/repositories/account_repository_impl.dart';
import '../../features/account/domain/repositories/account_repository.dart';
import '../../features/auth/data/datasources/auth_remote_data_source.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/cart/data/datasources/cart_remote_data_source.dart';
import '../../features/cart/data/local/prefs_guest_cart_store.dart';
import '../../features/cart/domain/guest_cart_store.dart';
import '../../features/cart/data/repositories/cart_repository_impl.dart';
import '../../features/cart/domain/repositories/cart_repository.dart';
import '../../features/catalogue/data/datasources/catalogue_remote_data_source.dart';
import '../../features/catalogue/data/repositories/catalogue_repository_impl.dart';
import '../../features/catalogue/domain/repositories/catalogue_repository.dart';
import '../../features/location/data/location_services_impl.dart';
import '../../features/location/domain/location_services.dart';
import '../../features/messaging/data/datasources/messaging_remote_data_source.dart';
import '../../features/messaging/data/repositories/messaging_repository_impl.dart';
import '../../features/messaging/domain/repositories/messaging_repository.dart';
import '../../features/notifications/data/datasources/notifications_remote_data_source.dart';
import '../../features/notifications/data/repositories/notifications_repository_impl.dart';
import '../../features/notifications/domain/repositories/notifications_repository.dart';
import '../../features/orders/data/datasources/orders_remote_data_source.dart';
import '../../features/orders/data/repositories/orders_repository_impl.dart';
import '../../features/orders/domain/repositories/orders_repository.dart';
import '../../features/statuses/data/datasources/statuses_remote_data_source.dart';
import '../../features/statuses/data/repositories/statuses_repository_impl.dart';
import '../../features/statuses/domain/repositories/statuses_repository.dart';
import '../../features/videos/data/datasources/videos_remote_data_source.dart';
import '../../features/videos/data/repositories/videos_repository_impl.dart';
import '../../features/videos/domain/repositories/videos_repository.dart';
import '../../features/watch/data/watch_repository_impl.dart';
import '../../features/watch/domain/watch_repository.dart';
import '../media/video_autoplay.dart';
import '../network/api_client.dart';
import '../network/dio_factory.dart';
import '../network/session_events.dart';
import '../push/push_messaging.dart';
import '../push/push_registrar.dart';
import '../storage/token_storage.dart';
import '../../shared/device/contact_picker.dart';
import '../../shared/device/vin_photo_reader.dart';

/// Localisateur de services. Les écrans ne l'utilisent que pour créer leurs BLoC :
/// `BlocProvider(create: (_) => OrdersListBloc(sl()))`.
final sl = GetIt.instance;

/// Enregistre toutes les dépendances. [tokenStorage] et [onboarding] remplaçables dans les tests.
Future<void> configureDependencies({
  TokenStorage? tokenStorage,
  OnboardingStore? onboarding,
  ThemeController? theme,
  VideoAutoplayController? videoAutoplay,
}) async {
  // ---- Cœur ----
  sl
    ..registerLazySingleton<TokenStorage>(() => tokenStorage ?? SecureTokenStorage())
    ..registerLazySingleton(SessionEvents.new)
    ..registerLazySingleton(() => DioFactory.create(storage: sl(), onSessionExpired: sl<SessionEvents>().notifyExpired))
    ..registerLazySingleton(() => ApiClient(sl()))
    ..registerLazySingleton<PushMessaging>(FirebasePushMessaging.new)
    ..registerLazySingleton(() => PushRegistrar(sl(), sl()));

  // ---- Fonctionnalités : une ligne par source de données et par dépôt ----
  _feature<AuthRepository, AuthRemoteDataSource>(
    () => AuthRemoteDataSource(sl()),
    () => AuthRepositoryImpl(sl(), sl(), beforeLogout: () => sl<PushRegistrar>().signingOut()),
  );
  _feature<CatalogueRepository, CatalogueRemoteDataSource>(
    () => CatalogueRemoteDataSource(sl()),
    () => CatalogueRepositoryImpl(sl()),
  );
  _feature<CartRepository, CartRemoteDataSource>(
    () => CartRemoteDataSource(sl()),
    () => CartRepositoryImpl(sl(), sl(), sl()),
  );
  _feature<OrdersRepository, OrdersRemoteDataSource>(
    () => OrdersRemoteDataSource(sl()),
    () => OrdersRepositoryImpl(sl(), sl()),
  );
  _feature<MessagingRepository, MessagingRemoteDataSource>(
    () => MessagingRemoteDataSource(sl()),
    () => MessagingRepositoryImpl(sl()),
  );
  _feature<AccountRepository, AccountRemoteDataSource>(
    () => AccountRemoteDataSource(sl()),
    () => AccountRepositoryImpl(sl(), sl()),
  );
  _feature<NotificationsRepository, NotificationsRemoteDataSource>(
    () => NotificationsRemoteDataSource(sl()),
    () => NotificationsRepositoryImpl(sl()),
  );

  _feature<StatusesRepository, StatusesRemoteDataSource>(
    () => StatusesRemoteDataSource(sl()),
    () => StatusesRepositoryImpl(sl(), sl()),
  );
  _feature<VideosRepository, VideosRemoteDataSource>(
    () => VideosRemoteDataSource(sl()),
    () => VideosRepositoryImpl(sl(), sl()),
  );

  sl.registerLazySingleton<WatchRepository>(() => WatchRepositoryImpl(sl()));

  // ---- Services de l'appareil ----
  sl
    ..registerLazySingleton<PositionProvider>(GeolocatorPositionProvider.new)
    ..registerLazySingleton<ContactPicker>(NativeContactPicker.new)
    ..registerLazySingleton<VinPhotoReader>(NativeVinPhotoReader.new)
    ..registerLazySingleton<LocationStore>(PrefsLocationStore.new)
    ..registerLazySingleton<GuestCartStore>(PrefsGuestCartStore.new)
    ..registerLazySingleton<RecentSearches>(PrefsRecentSearches.new)
    // Lu avant la création du routeur : la garde de navigation le consulte de façon synchrone.
    ..registerSingleton<OnboardingStore>(onboarding ?? await PrefsOnboardingStore.load())
    ..registerSingleton<ThemeController>(theme ?? await ThemeController.load())
    ..registerSingleton<VideoAutoplayController>(videoAutoplay ?? await VideoAutoplayController.load());
}

/// Source de données [D] et dépôt [R] (enregistré sous son interface) en singletons paresseux.
void _feature<R extends Object, D extends Object>(D Function() dataSource, R Function() repository) {
  sl
    ..registerLazySingleton<D>(dataSource)
    ..registerLazySingleton<R>(repository);
}
