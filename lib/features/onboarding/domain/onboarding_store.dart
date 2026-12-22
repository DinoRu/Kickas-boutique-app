/// Mémorise si la présentation de l'application a déjà été vue sur ce téléphone.
///
/// [seen] est lu de façon synchrone par la garde de navigation : l'implémentation
/// charge la valeur une fois au démarrage.
abstract interface class OnboardingStore {
  bool get seen;

  Future<void> markSeen();
}
