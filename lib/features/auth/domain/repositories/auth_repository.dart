import '../entities/app_user.dart';
import '../entities/phone_auth.dart';

/// Contrat de la fonctionnalité « auth ». La présentation ne connaît que lui :
/// on peut remplacer l'implémentation (API, faux dépôt de test) sans toucher aux BLoC.
///
/// Connexion et inscription par numéro de téléphone et code à usage unique.
abstract interface class AuthRepository {
  /// Utilisateur de la session enregistrée, ou `null` si aucune session valide.
  Future<AppUser?> restoreSession();

  /// Envoie un code au numéro (10 chiffres nationaux ou format international).
  Future<OtpChallenge> requestOtp({required String phone, required OtpChannel channel});

  /// Vérifie le code ; ouvre la session si le numéro a déjà un compte.
  Future<OtpOutcome> verifyOtp({required String phone, required String code});

  /// Crée le compte d'un numéro vérifié et ouvre la session.
  Future<AppUser> completeSignup({required String signupToken, required String name, required CustomerKind kind});

  Future<void> logout();
}
