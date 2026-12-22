import '../../../cart/domain/entities/checkout.dart';
import '../entities/account_inputs.dart';
import '../entities/pro_account.dart';
import '../entities/profile.dart';

abstract interface class AccountRepository {
  Future<Profile> profile();
  Future<Profile> updateProfile(ProfileUpdate update);

  /// Photo de profil (fichier choisi sur le téléphone) ; le serveur la recadre.
  Future<Profile> uploadAvatar(String filePath);
  Future<Profile> removeAvatar();

  Future<void> changePassword({required String current, required String next});

  /// Suppression définitive du compte (commandes et factures conservées côté serveur).
  Future<void> deleteAccount(String password);

  Future<List<Vehicle>> vehicles();
  Future<List<VehicleBrandOption>> vehicleOptions();
  Future<List<Vehicle>> addVehicle(VehicleInput input);
  Future<List<Vehicle>> updateVehicle(String id, VehicleInput input);
  Future<List<Vehicle>> setDefaultVehicle(String id);
  Future<List<Vehicle>> deleteVehicle(String id);

  Future<List<DeliveryAddress>> addresses();
  Future<List<DeliveryAddress>> addAddress(AddressInput input);
  Future<List<DeliveryAddress>> updateAddress(String id, AddressInput input);
  Future<List<DeliveryAddress>> setDefaultAddress(String id);
  Future<List<DeliveryAddress>> deleteAddress(String id);

  Future<ProAccount> proAccount();
}
