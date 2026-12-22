part of 'auth_bloc.dart';

sealed class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

/// Au démarrage : relit la session enregistrée.
final class AuthStarted extends AuthEvent {
  const AuthStarted();
}

/// Connexion ou inscription réussie (émis par PhoneAuthCubit).
final class AuthLoggedIn extends AuthEvent {
  const AuthLoggedIn(this.user);

  final AppUser user;

  @override
  List<Object?> get props => [user];
}

final class AuthLogoutRequested extends AuthEvent {
  const AuthLogoutRequested({this.message});

  /// Affiché sur l'écran de connexion (ex. « Votre compte a été supprimé. »).
  final String? message;

  @override
  List<Object?> get props => [message];
}

/// Renouvellement du jeton impossible (signal de l'intercepteur).
final class AuthSessionExpired extends AuthEvent {
  const AuthSessionExpired();
}
