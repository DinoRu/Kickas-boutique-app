import 'package:equatable/equatable.dart';

class ProductReview extends Equatable {
  const ProductReview({
    required this.id,
    required this.rating,
    required this.author,
    this.title,
    this.comment,
    this.vehicle,
    this.verified = false,
    this.adminReply,
    this.createdAt,
  });

  final String id;
  final int rating;
  final String author;
  final String? title;
  final String? comment;

  /// Véhicule du client (« Toyota Corolla 2018 »).
  final String? vehicle;

  /// Achat vérifié (le client a reçu la pièce).
  final bool verified;
  final String? adminReply;
  final DateTime? createdAt;

  @override
  List<Object?> get props => [id, rating, comment, adminReply];
}

class ProductReviews extends Equatable {
  const ProductReviews({this.average, this.count = 0, this.distribution = const {}, this.items = const []});

  static const empty = ProductReviews();

  final double? average;
  final int count;

  /// Nombre d'avis par note (1 à 5).
  final Map<int, int> distribution;
  final List<ProductReview> items;

  bool get isEmpty => count == 0;

  double share(int stars) => count == 0 ? 0 : (distribution[stars] ?? 0) / count;

  @override
  List<Object?> get props => [average, count, distribution, items];
}
