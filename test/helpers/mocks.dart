import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:gocab_mobile/features/watch/presentation/watch_cubit.dart';
import 'package:gocab_mobile/features/orders/domain/repositories/orders_repository.dart';
import 'package:gocab_mobile/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:gocab_mobile/features/location/domain/location_services.dart';
import 'package:gocab_mobile/features/account/domain/repositories/account_repository.dart';
import 'package:gocab_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:gocab_mobile/features/cart/domain/repositories/cart_repository.dart';
import 'package:gocab_mobile/features/catalogue/domain/repositories/catalogue_repository.dart';
import 'package:gocab_mobile/features/catalogue/domain/search/recent_searches.dart';
import 'package:gocab_mobile/features/messaging/domain/repositories/messaging_repository.dart';
import 'package:gocab_mobile/features/statuses/domain/repositories/statuses_repository.dart';
import 'package:gocab_mobile/features/videos/domain/repositories/videos_repository.dart';
import 'package:gocab_mobile/core/network/api_client.dart';
import 'package:gocab_mobile/core/push/push_messaging.dart';
import 'package:gocab_mobile/features/watch/domain/watch_repository.dart';
import 'package:mocktail/mocktail.dart';
import 'package:gocab_mobile/shared/device/vin_photo_reader.dart';

class MockWatchRepository extends Mock implements WatchRepository {}

class MockPushMessaging extends Mock implements PushMessaging {}

class MockApiClient extends Mock implements ApiClient {}

class MockAuthRepository extends Mock implements AuthRepository {}

class MockCatalogueRepository extends Mock implements CatalogueRepository {}

class MockCartRepository extends Mock implements CartRepository {}

class MockAccountRepository extends Mock implements AccountRepository {}

class MockOrdersRepository extends Mock implements OrdersRepository {}

class MockNotificationsRepository extends Mock implements NotificationsRepository {}

class MockLocationStore extends Mock implements LocationStore {}

class MockPositionProvider extends Mock implements PositionProvider {}

class MockMessagingRepository extends Mock implements MessagingRepository {}

class MockRecentSearches extends Mock implements RecentSearches {}

class MockStatusesRepository extends Mock implements StatusesRepository {}

class MockVideosRepository extends Mock implements VideosRepository {}

class MockVinPhotoReader extends Mock implements VinPhotoReader {}

/// Fournit les pièces suivies aux écrans qui montrent un cœur ou « Prévenez-moi ».
Widget withWatch(Widget child, {WatchRepository? repository}) =>
    BlocProvider(create: (_) => WatchCubit(repository ?? MockWatchRepository()), child: child);
