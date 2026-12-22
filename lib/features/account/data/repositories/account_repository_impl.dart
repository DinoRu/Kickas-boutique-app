import '../../../../core/network/api_client.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../cart/data/models/cart_mappers.dart';
import '../../../cart/domain/entities/checkout.dart';
import '../../domain/entities/account_inputs.dart';
import '../../domain/entities/pro_account.dart';
import '../../domain/entities/profile.dart';
import '../../domain/repositories/account_repository.dart';
import '../datasources/account_remote_data_source.dart';
import '../models/account_mappers.dart';

class AccountRepositoryImpl implements AccountRepository {
  AccountRepositoryImpl(this._remote, this._tokens);

  final AccountRemoteDataSource _remote;
  final TokenStorage _tokens;

  static List<Vehicle> _vehicles(List<dynamic> l) => l.cast<Json>().map(AccountMappers.vehicle).toList();
  static List<DeliveryAddress> _addresses(List<dynamic> l) => l.cast<Json>().map(CartMappers.address).toList();

  @override
  Future<Profile> profile() async => AccountMappers.profile(await _remote.profile());

  @override
  Future<Profile> updateProfile(ProfileUpdate update) async =>
      AccountMappers.profile(await _remote.updateProfile(update.toJson()));

  @override
  Future<Profile> uploadAvatar(String filePath) async => AccountMappers.profile(await _remote.uploadAvatar(filePath));

  @override
  Future<Profile> removeAvatar() async => AccountMappers.profile(await _remote.removeAvatar());

  @override
  Future<void> changePassword({required String current, required String next}) => _remote.changePassword(current, next);

  @override
  Future<void> deleteAccount(String password) => _remote.deleteAccount(password);

  @override
  Future<List<Vehicle>> vehicles() async =>
      // Visiteur sans compte : pas de garage.
      await _tokens.read() == null ? const [] : _vehicles(await _remote.vehicles());

  @override
  Future<List<VehicleBrandOption>> vehicleOptions() async =>
      (await _remote.vehicleOptions()).cast<Json>().map(AccountMappers.vehicleOption).toList();

  @override
  Future<List<Vehicle>> addVehicle(VehicleInput input) async => _vehicles(await _remote.addVehicle(input.toJson()));

  @override
  Future<List<Vehicle>> updateVehicle(String id, VehicleInput input) async =>
      _vehicles(await _remote.updateVehicle(id, input.toJson()));

  @override
  Future<List<Vehicle>> setDefaultVehicle(String id) async => _vehicles(await _remote.setDefaultVehicle(id));

  @override
  Future<List<Vehicle>> deleteVehicle(String id) async => _vehicles(await _remote.deleteVehicle(id));

  @override
  Future<List<DeliveryAddress>> addresses() async => _addresses(await _remote.addresses());

  @override
  Future<List<DeliveryAddress>> addAddress(AddressInput input) async =>
      _addresses(await _remote.addAddress(input.toJson()));

  @override
  Future<List<DeliveryAddress>> updateAddress(String id, AddressInput input) async =>
      _addresses(await _remote.updateAddress(id, input.toJson()));

  @override
  Future<List<DeliveryAddress>> setDefaultAddress(String id) async => _addresses(await _remote.setDefaultAddress(id));

  @override
  Future<List<DeliveryAddress>> deleteAddress(String id) async => _addresses(await _remote.deleteAddress(id));

  @override
  Future<ProAccount> proAccount() async => AccountMappers.pro(await _remote.pro());
}
