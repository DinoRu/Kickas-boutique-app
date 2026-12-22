import '../../../../core/network/api_client.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/account_inputs.dart';
import '../../domain/entities/pro_account.dart';
import '../../domain/entities/profile.dart';

abstract final class AccountMappers {
  static Profile profile(Json j) {
    final client = j['client'] as Json? ?? const {};
    final stats = j['stats'] as Json? ?? const {};
    final pro = j['pro'] as Json?;
    return Profile(
      userId: j['id'] as String,
      username: j['username'] as String,
      fullName: j['full_name'] as String? ?? j['username'] as String,
      avatarUrl: j['avatar_url'] as String?,
      memberSince: Fmt.parseDate(j['member_since'] as String?),
      clientName: client['name'] as String? ?? '',
      contactName: client['contact_name'] as String?,
      phone: client['phone'] as String?,
      email: client['email'] as String?,
      address: client['address'] as String?,
      proStatus: ProStatus.parse(pro?['status'] as String?),
      stats: ProfileStats(
        ordersTotal: stats['orders_total'] as int? ?? 0,
        ordersInProgress: stats['orders_in_progress'] as int? ?? 0,
        totalSpent: Fmt.parseAmount(stats['total_spent']) ?? 0,
        unreadMessages: stats['unread_messages'] as int? ?? 0,
        vehicles: stats['vehicles'] as int? ?? 0,
        addresses: stats['addresses'] as int? ?? 0,
      ),
    );
  }

  static Vehicle vehicle(Json j) {
    final photos = (j['photos'] as List? ?? const []).cast<Json>();
    return Vehicle(
      id: j['id'] as String,
      vehicleModelId: j['vehicle_model_id'] as String?,
      brandName: j['brand_name'] as String? ?? '',
      modelName: j['model_name'] as String? ?? '',
      year: j['year'] as int?,
      engine: j['engine'] as String?,
      nickname: j['nickname'] as String?,
      isDefault: j['is_default'] as bool? ?? false,
      thumbnailUrl: photos.isEmpty ? null : photos.first['thumbnail_url'] as String?,
      brandId: j['brand_id'] as String?,
      vin: j['vin'] as String?,
      plate: j['plate'] as String?,
      isCustom: j['is_custom'] as bool? ?? false,
    );
  }

  static VehicleBrandOption vehicleOption(Json j) => VehicleBrandOption(
    id: j['id'] as String,
    name: j['name'] as String,
    models: [
      for (final m in (j['models'] as List? ?? const []).cast<Json>())
        (id: m['id'] as String, name: m['name'] as String),
    ],
  );

  static ProAccount pro(Json j) {
    final v = j['verification'] as Json? ?? const {};
    return ProAccount(
      status: ProStatus.parse(j['status'] as String?),
      type: j['type'] as String?,
      typeLabel: j['type_label'] as String?,
      company: j['company'] as String?,
      address: j['address'] as String?,
      adminNote: j['admin_note'] as String?,
      requestedAt: Fmt.parseDate(j['requested_at'] as String?),
      verification: ProVerification(
        idCards: v['id_card'] as int? ?? 0,
        premisesPhotos: v['premises'] as int? ?? 0,
        location: v['location'] as bool? ?? false,
        complete: v['complete'] as bool? ?? false,
      ),
    );
  }
}
