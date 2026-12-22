part of 'auth_bloc.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

final class AuthState extends Equatable {
  const AuthState._({required this.status, this.user, this.message});

  const AuthState.unknown() : this._(status: AuthStatus.unknown);

  const AuthState.authenticated(AppUser user) : this._(status: AuthStatus.authenticated, user: user);

  const AuthState.unauthenticated({String? message}) : this._(status: AuthStatus.unauthenticated, message: message);

  final AuthStatus status;
  final AppUser? user;

  /// Message à afficher sur l'écran de connexion (ex. session expirée).
  final String? message;

  @override
  List<Object?> get props => [status, user, message];
}
