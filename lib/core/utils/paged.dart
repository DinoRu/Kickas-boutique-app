import 'package:equatable/equatable.dart';

/// Page renvoyée par l'API : `{items, total, page, limit, pages}`.
class Paged<T> extends Equatable {
  const Paged({required this.items, required this.total, required this.page, required this.pages});

  factory Paged.fromJson(Map<String, dynamic> json, T Function(Map<String, dynamic>) item) => Paged(
    items: (json['items'] as List).cast<Map<String, dynamic>>().map(item).toList(),
    total: json['total'] as int? ?? 0,
    page: json['page'] as int? ?? 1,
    pages: json['pages'] as int? ?? 1,
  );

  final List<T> items;
  final int total;
  final int page;
  final int pages;

  bool get hasMore => page < pages;

  @override
  List<Object?> get props => [items, total, page, pages];
}
