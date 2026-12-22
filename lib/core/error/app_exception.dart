import 'package:equatable/equatable.dart';

/// Erreur métier ou technique présentée telle quelle à l'utilisateur.
///
/// L'API renvoie `{"detail": "message en français"}` : ce message est repris
/// dans [message]. Les dépôts ne lèvent que des [AppException].
class AppException extends Equatable implements Exception {
  const AppException(this.message, {this.statusCode, this.kind = AppErrorKind.server});

  const AppException.network()
    : message = 'Connexion impossible. Vérifiez votre réseau puis réessayez.',
      statusCode = null,
      kind = AppErrorKind.network;

  const AppException.unauthorized()
    : message = 'Session expirée. Veuillez vous reconnecter.',
      statusCode = 401,
      kind = AppErrorKind.unauthorized;

  const AppException.unknown()
    : message = 'Une erreur inattendue est survenue.',
      statusCode = null,
      kind = AppErrorKind.unknown;

  final String message;
  final int? statusCode;
  final AppErrorKind kind;

  bool get isNotFound => statusCode == 404;

  @override
  List<Object?> get props => [message, statusCode, kind];

  @override
  String toString() => 'AppException($statusCode, $message)';
}

enum AppErrorKind { network, unauthorized, server, unknown }
