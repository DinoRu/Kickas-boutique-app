part of 'cart_bloc.dart';

/// Résultat ponctuel d'une action, pour un message à l'écran.
final class CartNotice extends Equatable {
  const CartNotice(this.message, {this.isError = false, required this.seq});

  final String message;
  final bool isError;

  /// Distingue deux messages identiques successifs.
  final int seq;

  @override
  List<Object?> get props => [message, isError, seq];
}

final class CartState extends Equatable {
  const CartState({
    this.status = LoadStatus.initial,
    this.cart = Cart.empty,
    this.busyItems = const {},
    this.notice,
    this.deselected = const {},
  });

  final LoadStatus status;
  final Cart cart;

  /// Lignes en cours de mise à jour (boutons désactivés).
  final Set<String> busyItems;
  final CartNotice? notice;

  /// Articles décochés (tout nouvel article arrive coché, comme sur les grandes boutiques en ligne).
  final Set<String> deselected;

  int get count => cart.itemCount;

  bool isSelected(String itemId) => !deselected.contains(itemId);
  List<CartLine> get selectedLines => [
    for (final l in cart.lines)
      if (isSelected(l.itemId)) l,
  ];
  bool get allSelected => cart.lines.isNotEmpty && cart.lines.every((l) => isSelected(l.itemId));
  bool get noneSelected => selectedLines.isEmpty;

  /// Nombre de pièces cochées (quantités comprises).
  int get selectedCount => selectedLines.fold(0, (n, l) => n + l.quantity);
  num get selectedTotal => selectedLines.fold<num>(0, (t, l) => t + (l.lineTotal ?? 0));

  /// Économie pro sur les articles cochés (prix public − prix pro).
  num get selectedSavings => selectedLines.fold<num>(0, (t, l) {
    final list = l.listUnitPrice, unit = l.unitPrice;
    return list != null && unit != null && list > unit ? t + (list - unit) * l.quantity : t;
  });

  /// Un article coché pose problème (stock, indisponible) : on ne peut pas commander.
  bool get selectionHasIssue => selectedLines.any((l) => l.issue != null || !l.available);

  /// Identifiants à envoyer à la validation : `null` quand tout est coché (tout le panier).
  List<String>? get selectedIds => allSelected ? null : [for (final l in selectedLines) l.itemId];

  CartState copyWith({
    LoadStatus? status,
    Cart? cart,
    Set<String>? busyItems,
    CartNotice? notice,
    Set<String>? deselected,
  }) => CartState(
    status: status ?? this.status,
    cart: cart ?? this.cart,
    busyItems: busyItems ?? this.busyItems,
    notice: notice ?? this.notice,
    deselected: deselected ?? this.deselected,
  );

  @override
  List<Object?> get props => [status, cart, busyItems, notice, deselected];
}
