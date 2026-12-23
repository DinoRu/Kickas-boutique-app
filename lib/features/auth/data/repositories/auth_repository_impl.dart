import '../../../../core/error/app_exception.dart';
import '../../../../core/storage/token_storage.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/phone_auth.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._remote, this._tokens, {this.beforeLogout});

  final AuthRemoteDataSource _remote;
  final TokenStorage _tokens;

  /// Dernier appel fait avec la session du compte (téléphone retiré des notifications).
  final Future<void> Function()? beforeLogout;

  @override
  Future<AppUser?> restoreSession() async {
    if (await _tokens.read() == null) return null;
    try {
      return await _remote.me();
    } on AppException catch (e) {
      // Hors ligne : on garde les jetons, l'utilisateur réessaiera.
      if (e.kind == AppErrorKind.network) rethrow;
      await _tokens.clear();
      return null;
    }
  }

  @override
  Future<OtpChallenge> requestOtp({required String phone, required OtpChannel channel}) =>
      _remote.requestOtp(phone, channel);

  @override
  Future<OtpOutcome> verifyOtp({required String phone, required String code}) async {
    final result = await _remote.verifyOtp(phone, code);
    return switch (result) {
      (tokens: final AuthTokens tokens, signupToken: _) => await _signIn(tokens),
      (tokens: null, signupToken: final String token) => OtpProfileRequired(token),
      _ => throw const AppException.unknown(),
    };
  }

  Future<OtpSignedIn> _signIn(AuthTokens tokens) async {
    await _tokens.write(tokens);
    return OtpSignedIn(await _remote.me());
  }

  @override
  Future<AppUser> completeSignup({
    required String signupToken,
    required String name,
    required CustomerKind kind,
  }) async {
    await _tokens.write(await _remote.completeSignup(signupToken, name, kind));
    return _remote.me();
  }

  @override
  Future<void> logout() async {
    final tokens = await _tokens.read();
    if (tokens != null) await beforeLogout?.call();
    await _tokens.clear();
    if (tokens != null) {
      try {
        await _remote.logout(tokens.refreshToken);
      } catch (_) {
        // Déconnexion locale quoi qu'il arrive.
      }
    }
  }
}
