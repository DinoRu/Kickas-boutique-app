import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/bloc/load_status.dart';
import '../../../../../core/error/app_exception.dart';
import '../../../domain/entities/product_reviews.dart';
import '../../../domain/repositories/catalogue_repository.dart';

typedef ReviewsListState = ({LoadStatus status, ProductReviews reviews, String? error});

/// Tous les avis d'une pièce (feuille « Voir tous les avis »).
class ReviewsListCubit extends Cubit<ReviewsListState> {
  ReviewsListCubit(this._repository, this.productId)
    : super((status: LoadStatus.initial, reviews: ProductReviews.empty, error: null));

  final CatalogueRepository _repository;
  final String productId;

  Future<void> load() async {
    emit((status: LoadStatus.loading, reviews: state.reviews, error: null));
    try {
      emit((status: LoadStatus.success, reviews: await _repository.reviews(productId, limit: 50), error: null));
    } on AppException catch (e) {
      emit((status: LoadStatus.failure, reviews: state.reviews, error: e.message));
    }
  }
}
