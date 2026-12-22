import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../domain/entities/shop_video.dart';
import '../../domain/repositories/videos_repository.dart';

class VideoFeedState extends Equatable {
  const VideoFeedState({this.items = const [], this.loading = false, this.error, this.since, this.nextOffset});

  final List<ShopVideo> items;
  final bool loading;
  final String? error;
  final String? since;
  final int? nextOffset;

  /// Il reste des pages (ou la première n'est pas encore arrivée).
  bool get hasMore => since == null || nextOffset != null;

  VideoFeedState copyWith({List<ShopVideo>? items, bool? loading, String? error}) => VideoFeedState(
    items: items ?? this.items,
    loading: loading ?? this.loading,
    error: error,
    since: since,
    nextOffset: nextOffset,
  );

  @override
  List<Object?> get props => [items, loading, error, since, nextOffset];
}

/// Fil de vidéos : pages, j'aime et audience. Sert au lecteur et au bandeau de l'accueil.
class VideoFeedCubit extends Cubit<VideoFeedState> {
  VideoFeedCubit(this._repository) : super(const VideoFeedState());

  final VideosRepository _repository;

  /// Une mesure par vidéo et par ouverture du fil suffit : la lecture tourne en boucle.
  final _sent = <(String, VideoEvent)>{};

  /// Repart du début. [first] : vidéo à montrer en tête.
  Future<void> load({String? first}) async {
    emit(state.copyWith(loading: true));
    try {
      final page = await _repository.feed(first: first);
      _sent.clear();
      if (!isClosed) emit(VideoFeedState(items: page.items, since: page.since, nextOffset: page.nextOffset));
      _first = first;
    } on AppException catch (e) {
      if (!isClosed) emit(state.copyWith(loading: false, error: e.message));
    }
  }

  String? _first;

  Future<void> loadMore() async {
    final offset = state.nextOffset;
    if (offset == null || state.loading) return;
    emit(state.copyWith(loading: true));
    try {
      final page = await _repository.feed(since: state.since, offset: offset, first: _first);
      if (isClosed) return;
      final known = {for (final v in state.items) v.id};
      emit(
        VideoFeedState(
          items: [...state.items, ...page.items.where((v) => !known.contains(v.id))],
          since: state.since,
          nextOffset: page.nextOffset,
        ),
      );
    } on AppException catch (e) {
      if (!isClosed) emit(state.copyWith(loading: false, error: e.message));
    }
  }

  Future<void> record(String videoId, VideoEvent event) async {
    if (!_sent.add((videoId, event))) return;
    try {
      await _repository.record(videoId, event);
    } on AppException {
      // Mesure d'audience : sans effet pour le client.
    }
  }

  /// Affiché tout de suite, annulé si l'API refuse.
  Future<void> setLiked(String videoId, bool liked) async {
    final before = state.items.where((v) => v.id == videoId).firstOrNull;
    if (before == null || before.liked == liked) return;
    _replace(before.withLike(liked: liked, count: (before.likeCount + (liked ? 1 : -1)).clamp(0, 1 << 31)));
    try {
      final count = await _repository.like(videoId, liked: liked);
      final now = state.items.where((v) => v.id == videoId).firstOrNull;
      // Touché à nouveau entre-temps : c'est la dernière réponse qui compte.
      if (now != null && now.liked == liked) _replace(now.withLike(liked: liked, count: count));
    } on AppException {
      final now = state.items.where((v) => v.id == videoId).firstOrNull;
      if (now != null && now.liked == liked) _replace(before);
    }
  }

  void _replace(ShopVideo video) {
    if (isClosed) return;
    emit(state.copyWith(items: [for (final v in state.items) v.id == video.id ? video : v]));
  }
}
