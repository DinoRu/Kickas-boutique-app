/// Statut commun des états de chargement.
enum LoadStatus {
  initial,
  loading,
  success,
  failure;

  bool get isLoading => this == LoadStatus.loading;
  bool get isFailure => this == LoadStatus.failure;
  bool get isSuccess => this == LoadStatus.success;
}
