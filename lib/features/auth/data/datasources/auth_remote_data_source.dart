import 'package:dio/dio.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/auth_interceptor.dart';
import '../../../../core/storage/token_storage.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/phone_auth.dart';

class AuthRemoteDataSource {
  AuthRemoteDataSource(this._api);

  final ApiClient _api;

  static final _public = Options(extra: {AuthInterceptor.skipAuth: true});

  Future<OtpChallenge> requestOtp(String phone, OtpChannel channel) async {
    final j = await _api.post<Json>(
      '/auth/otp/request',
      data: {'phone': phone, 'channel': channel.apiValue},
      options: _public,
    );
    return OtpChallenge(
      phone: j['phone'] as String,
      displayPhone: j['display_phone'] as String,
      operator: j['operator'] as String,
      channel: OtpChannel.values.firstWhere((c) => c.apiValue == j['channel'], orElse: () => channel),
      expiresIn: Duration(seconds: (j['expires_in'] as num).toInt()),
      resendIn: Duration(seconds: (j['resend_in'] as num).toInt()),
      debugCode: j['debug_code'] as String?,
    );
  }

  /// Jetons de session (numéro connu) ou jeton d'inscription (numéro nouveau).
  Future<({AuthTokens? tokens, String? signupToken})> verifyOtp(String phone, String code) async {
    final j = await _api.post<Json>('/auth/otp/verify', data: {'phone': phone, 'code': code}, options: _public);
    if (j['status'] == 'authenticated') return (tokens: AuthTokens.fromJson(j), signupToken: null);
    return (tokens: null, signupToken: j['signup_token'] as String?);
  }

  Future<AuthTokens> completeSignup(String signupToken, String name, CustomerKind kind) async {
    final j = await _api.post<Json>(
      '/auth/otp/signup',
      data: {'signup_token': signupToken, 'name': name, 'kind': kind.apiValue},
      options: _public,
    );
    return AuthTokens.fromJson(j);
  }

  Future<AppUser> me() async => userFromJson(await _api.get<Json>('/auth/me'));

  Future<void> logout(String refreshToken) =>
      _api.post<dynamic>('/auth/logout', data: {'refresh_token': refreshToken}, options: _public);

  static AppUser userFromJson(Json j) => AppUser(
    id: j['id'] as String,
    username: j['username'] as String,
    fullName: (j['full_name'] as String?) ?? j['username'] as String,
    role: j['role'] as String,
    avatarUrl: j['avatar_url'] as String?,
    phone: j['phone'] as String?,
  );
}
