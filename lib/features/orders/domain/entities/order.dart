import 'package:equatable/equatable.dart';

enum OrderStatus {
  offered('Offre'),
  pending('En attente'),
  confirmed('Confirmée'),
  shipped('Expédiée'),
  ready('Prête au retrait'),
  delivered('Livrée'),
  cancelled('Annulée');

  const OrderStatus(this.label);
  final String label;

  static OrderStatus parse(String? v) =>
      OrderStatus.values.firstWhere((s) => s.name == v, orElse: () => OrderStatus.pending);
}

enum OrderPaymentStatus {
  unpaid('Non payée'),
  pending('Paiement en cours'),
  paid('Payée'),
  refunded('Remboursée');

  const OrderPaymentStatus(this.label);
  final String label;

  static OrderPaymentStatus parse(String? v) =>
      OrderPaymentStatus.values.firstWhere((s) => s.name == v, orElse: () => OrderPaymentStatus.unpaid);
}

class OrderLine extends Equatable {
  const OrderLine({
    required this.id,
    this.itemId,
    required this.reference,
    required this.designation,
    required this.quantity,
    this.unitPrice,
    this.lineTotal,
    this.thumbnailUrl,
    this.backorderQuantity = 0,
  });

  final String id;
  final String? itemId;

  /// Pré-commande : pièces commandées chez le fournisseur pour ce client.
  final int backorderQuantity;

  /// Photo de la fiche d'origine (absente si la fiche a été supprimée).
  final String? thumbnailUrl;
  final String reference;
  final String designation;
  final int quantity;
  final num? unitPrice;
  final num? lineTotal;

  @override
  List<Object?> get props => [id, quantity, lineTotal];
}

class Order extends Equatable {
  const Order({
    required this.id,
    required this.orderNumber,
    required this.status,
    this.orderDate,
    this.estimatedDeliveryDate,
    this.lines = const [],
    this.totalHt = 0,
    this.vat = 0,
    this.totalTtc = 0,
    this.discount = 0,
    this.isPickup = false,
    this.pickupPointName,
    this.pickupCode,
    this.pickupQr,
    this.pickupDeadline,
    this.deliveryAddress,
    this.courierName,
    this.courierPhone,
    this.trackingNumber,
    this.paymentMethod,
    this.paymentOperator,
    this.paymentStatus = OrderPaymentStatus.unpaid,
    this.invoiceNumber,
    this.receivedByClient = false,
    this.createdAt,
  });

  final String id;
  final String orderNumber;
  final OrderStatus status;
  final DateTime? orderDate;
  final DateTime? estimatedDeliveryDate;
  final List<OrderLine> lines;
  final num totalHt;
  final num vat;
  final num totalTtc;
  final num discount;
  final bool isPickup;
  final String? pickupPointName;
  final String? pickupCode;

  /// QR code du retrait (contenu « KICKAS-RETRAIT:… » et grille), montré au comptoir.
  final PickupQr? pickupQr;
  final DateTime? pickupDeadline;
  final String? deliveryAddress;
  final String? courierName;
  final String? courierPhone;
  final String? trackingNumber;
  final String? paymentMethod;
  final String? paymentOperator;
  final OrderPaymentStatus paymentStatus;
  final String? invoiceNumber;
  final bool receivedByClient;
  final DateTime? createdAt;

  /// Une commande en retrait « livrée » est « retirée ».
  String get statusLabel => status == OrderStatus.delivered && isPickup ? 'Retirée' : status.label;

  int get itemCount => lines.fold(0, (n, l) => n + l.quantity);

  bool get isMobileMoney => paymentMethod == 'mobile_money';

  bool get canPay =>
      isMobileMoney &&
      paymentStatus != OrderPaymentStatus.paid &&
      paymentStatus != OrderPaymentStatus.refunded &&
      status != OrderStatus.cancelled &&
      status != OrderStatus.offered;

  bool get canCancel => status == OrderStatus.pending && paymentStatus != OrderPaymentStatus.paid;

  bool get canConfirmReception => status == OrderStatus.shipped && !isPickup && !receivedByClient;

  /// Étapes de la frise de suivi.
  List<OrderStatus> get steps => isPickup
      ? const [OrderStatus.pending, OrderStatus.confirmed, OrderStatus.ready, OrderStatus.delivered]
      : const [OrderStatus.pending, OrderStatus.confirmed, OrderStatus.shipped, OrderStatus.delivered];

  @override
  List<Object?> get props => [id, status, paymentStatus, totalTtc, lines, receivedByClient, pickupCode];
}

/// Page de paiement Mobile Money à ouvrir.
class PaymentSession extends Equatable {
  const PaymentSession({required this.url, required this.transactionId});

  final String url;
  final String transactionId;

  /// Serveur en mode test (aucun agrégateur configuré) : le paiement est simulé dans l'application,
  /// sans ouvrir la page web de simulation (qui demanderait de se connecter dans le navigateur).
  bool get isTest => url.contains('/paiement/simulation');

  @override
  List<Object?> get props => [url, transactionId];
}

/// QR code de retrait : grille calculée par le serveur (une ligne de « 0 »/« 1 » par rangée).
class PickupQr extends Equatable {
  const PickupQr({required this.payload, required this.modules});

  final String payload;
  final List<String> modules;

  @override
  List<Object?> get props => [payload];
}
