import 'package:equatable/equatable.dart';

/// Modification des informations personnelles (`PUT /shop/profile`).
class ProfileUpdate extends Equatable {
  const ProfileUpdate({required this.fullName, required this.phone, this.email, this.address});

  final String fullName;
  final String phone;
  final String? email;
  final String? address;

  Map<String, dynamic> toJson() => {
    'full_name': fullName.trim(),
    'phone': phone.trim(),
    'email': _blank(email),
    'address': _blank(address),
  };

  @override
  List<Object?> get props => [fullName, phone, email, address];
}

/// Véhicule du garage : modèle du référentiel, ou marque + modèle saisis à la main.
class VehicleInput extends Equatable {
  const VehicleInput({
    this.vehicleModelId,
    this.customBrand,
    this.customModel,
    this.year,
    this.engine,
    this.plate,
    this.vin,
    this.nickname,
    this.isDefault = false,
  });

  final String? vehicleModelId;
  final String? customBrand;
  final String? customModel;
  final int? year;
  final String? engine;
  final String? plate;
  final String? vin;
  final String? nickname;
  final bool isDefault;

  Map<String, dynamic> toJson() => {
    'vehicle_model_id': vehicleModelId,
    'custom_brand': vehicleModelId == null ? _blank(customBrand) : null,
    'custom_model': vehicleModelId == null ? _blank(customModel) : null,
    'year': year,
    'engine': _blank(engine),
    'plate': _blank(plate)?.toUpperCase(),
    'vin': _blank(vin)?.toUpperCase(),
    'nickname': _blank(nickname),
    'is_default': isDefault,
  };

  @override
  List<Object?> get props => [vehicleModelId, customBrand, customModel, year, engine, plate, vin, nickname, isDefault];
}

/// Adresse de livraison.
class AddressInput extends Equatable {
  const AddressInput({
    required this.label,
    required this.recipient,
    required this.phone,
    this.city = 'Abidjan',
    required this.area,
    this.details,
    this.isDefault = false,
  });

  final String label;
  final String recipient;
  final String phone;
  final String city;
  final String area;
  final String? details;
  final bool isDefault;

  Map<String, dynamic> toJson() => {
    'label': label.trim(),
    'recipient': recipient.trim(),
    'phone': phone.trim(),
    'city': city.trim(),
    'area': area.trim(),
    'details': _blank(details),
    'is_default': isDefault,
  };

  @override
  List<Object?> get props => [label, recipient, phone, city, area, details, isDefault];
}

/// Marque et modèles proposés pour ajouter un véhicule (`/shop/profile/vehicle-options`).
class VehicleBrandOption extends Equatable {
  const VehicleBrandOption({required this.id, required this.name, this.models = const []});

  final String id;
  final String name;
  final List<({String id, String name})> models;

  @override
  List<Object?> get props => [id, name, models];
}

String? _blank(String? v) => v == null || v.trim().isEmpty ? null : v.trim();
