import 'package:equatable/equatable.dart';

class ProfileStats extends Equatable {
  const ProfileStats({
    this.ordersTotal = 0,
    this.ordersInProgress = 0,
    this.totalSpent = 0,
    this.unreadMessages = 0,
    this.vehicles = 0,
    this.addresses = 0,
  });

  final int ordersTotal;
  final int ordersInProgress;
  final num totalSpent;
  final int unreadMessages;
  final int vehicles;
  final int addresses;

  @override
  List<Object?> get props => [ordersTotal, ordersInProgress, totalSpent, unreadMessages, vehicles, addresses];
}

class Vehicle extends Equatable {
  const Vehicle({
    required this.id,
    this.vehicleModelId,
    required this.brandName,
    required this.modelName,
    this.year,
    this.engine,
    this.nickname,
    this.isDefault = false,
    this.thumbnailUrl,
    this.brandId,
    this.vin,
    this.plate,
    this.isCustom = false,
  });

  final String id;

  /// Modèle du référentiel (null pour un véhicule saisi à la main).
  final String? vehicleModelId;
  final String brandName;
  final String modelName;
  final int? year;
  final String? engine;
  final String? nickname;
  final bool isDefault;
  final String? thumbnailUrl;
  final String? brandId;

  /// Numéro de châssis (VIN, champ « E » de la carte grise) et immatriculation.
  final String? vin;
  final String? plate;

  /// Marque/modèle saisis à la main (hors référentiel).
  final bool isCustom;

  /// « 2019 · 1.5 · AB-123-CD »
  String get details => [year?.toString(), engine, plate].whereType<String>().where((s) => s.isNotEmpty).join(' · ');

  String get title => nickname?.isNotEmpty == true ? nickname! : '$brandName $modelName';

  @override
  List<Object?> get props => [
    id,
    vehicleModelId,
    brandName,
    modelName,
    isDefault,
    year,
    engine,
    nickname,
    vin,
    plate,
    thumbnailUrl,
  ];
}

class Profile extends Equatable {
  const Profile({
    required this.userId,
    required this.username,
    required this.fullName,
    this.avatarUrl,
    this.memberSince,
    required this.clientName,
    this.contactName,
    this.phone,
    this.email,
    this.address,
    this.stats = const ProfileStats(),
    this.proStatus = ProStatus.none,
  });

  final String userId;
  final String username;
  final String fullName;
  final String? avatarUrl;
  final DateTime? memberSince;
  final String clientName;
  final String? contactName;
  final String? phone;
  final String? email;

  /// Adresse de la fiche client (facturation).
  final String? address;
  final ProfileStats stats;
  final ProStatus proStatus;

  @override
  List<Object?> get props => [
    userId,
    fullName,
    clientName,
    contactName,
    phone,
    email,
    address,
    stats,
    proStatus,
    avatarUrl,
  ];
}

enum ProStatus {
  none('Particulier'),
  pending('Demande en cours'),
  approved('Compte pro'),
  rejected('Demande refusée');

  const ProStatus(this.label);
  final String label;

  static ProStatus parse(String? v) => ProStatus.values.firstWhere((s) => s.name == v, orElse: () => ProStatus.none);
}
