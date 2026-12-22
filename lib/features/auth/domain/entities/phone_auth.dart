import 'package:equatable/equatable.dart';

import 'app_user.dart';

/// Canal d'envoi du code de connexion.
enum OtpChannel {
  sms('sms', 'SMS'),
  whatsapp('whatsapp', 'WhatsApp');

  const OtpChannel(this.apiValue, this.label);

  final String apiValue;
  final String label;

  OtpChannel get other => this == sms ? whatsapp : sms;
}

/// Profil choisi à l'inscription.
enum CustomerKind {
  particulier('particulier', 'Particulier', 'Pour ma voiture'),
  mecanicien('mecanicien', 'Mécanicien', 'Pour mes clients'),
  revendeur('revendeur', 'Revendeur', 'Pour ma boutique');

  const CustomerKind(this.apiValue, this.label, this.hint);

  final String apiValue;
  final String label;
  final String hint;
}

/// Code envoyé : numéro normalisé, délais, et en développement le code lui-même.
class OtpChallenge extends Equatable {
  const OtpChallenge({
    required this.phone,
    required this.displayPhone,
    required this.operator,
    required this.channel,
    required this.expiresIn,
    required this.resendIn,
    this.debugCode,
  });

  /// `+2250758123456`
  final String phone;

  /// `07 58 12 34 56`
  final String displayPhone;
  final String operator;
  final OtpChannel channel;
  final Duration expiresIn;
  final Duration resendIn;

  /// Renvoyé par l'API seulement en développement (aucun SMS réellement envoyé).
  final String? debugCode;

  @override
  List<Object?> get props => [phone, displayPhone, operator, channel, expiresIn, resendIn, debugCode];
}

/// Résultat de la vérification du code.
sealed class OtpOutcome extends Equatable {
  const OtpOutcome();
}

/// Numéro connu : session ouverte.
final class OtpSignedIn extends OtpOutcome {
  const OtpSignedIn(this.user);

  final AppUser user;

  @override
  List<Object?> get props => [user];
}

/// Numéro nouveau : il reste à compléter le profil, avec ce jeton (valable quelques minutes).
final class OtpProfileRequired extends OtpOutcome {
  const OtpProfileRequired(this.signupToken);

  final String signupToken;

  @override
  List<Object?> get props => [signupToken];
}
