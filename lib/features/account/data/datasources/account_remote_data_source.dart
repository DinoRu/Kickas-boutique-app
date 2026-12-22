import 'package:dio/dio.dart';

import '../../../../core/network/api_client.dart';

class AccountRemoteDataSource {
  AccountRemoteDataSource(this._api);

  final ApiClient _api;
  static const _base = '/shop/profile';

  Future<Json> profile() => _api.get<Json>(_base);
  Future<Json> updateProfile(Json body) => _api.put<Json>(_base, data: body);

  Future<Json> uploadAvatar(String filePath) async => _api.post<Json>(
    '$_base/avatar',
    data: FormData.fromMap({'file': await MultipartFile.fromFile(filePath, filename: 'avatar.jpg')}),
  );
  Future<Json> removeAvatar() => _api.delete<Json>('$_base/avatar');

  Future<void> changePassword(String current, String next) =>
      _api.post<void>('$_base/password', data: {'current_password': current, 'new_password': next});
  Future<void> deleteAccount(String password) => _api.post<void>('$_base/delete', data: {'password': password});

  Future<List<dynamic>> vehicles() => _api.get<List<dynamic>>('$_base/vehicles');
  Future<List<dynamic>> vehicleOptions() => _api.get<List<dynamic>>('$_base/vehicle-options');
  Future<List<dynamic>> addVehicle(Json body) => _api.post<List<dynamic>>('$_base/vehicles', data: body);
  Future<List<dynamic>> updateVehicle(String id, Json body) =>
      _api.put<List<dynamic>>('$_base/vehicles/$id', data: body);
  Future<List<dynamic>> setDefaultVehicle(String id) => _api.post<List<dynamic>>('$_base/vehicles/$id/default');
  Future<List<dynamic>> deleteVehicle(String id) => _api.delete<List<dynamic>>('$_base/vehicles/$id');

  Future<List<dynamic>> addresses() => _api.get<List<dynamic>>('$_base/addresses');
  Future<List<dynamic>> addAddress(Json body) => _api.post<List<dynamic>>('$_base/addresses', data: body);
  Future<List<dynamic>> updateAddress(String id, Json body) =>
      _api.put<List<dynamic>>('$_base/addresses/$id', data: body);
  Future<List<dynamic>> setDefaultAddress(String id) => _api.post<List<dynamic>>('$_base/addresses/$id/default');
  Future<List<dynamic>> deleteAddress(String id) => _api.delete<List<dynamic>>('$_base/addresses/$id');

  Future<Json> pro() => _api.get<Json>('$_base/pro');
}
