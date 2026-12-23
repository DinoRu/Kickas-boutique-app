import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/di/injection.dart';
import '../../../core/error/app_exception.dart';
import '../../../shared/widgets/state_views.dart';
import '../../catalogue/domain/entities/product.dart';
import '../../catalogue/presentation/widgets/product_card.dart';
import '../domain/watch_repository.dart';
import 'watch_cubit.dart';

/// Favoris, du plus récent au plus ancien. Un cœur retiré reste affiché, éteint, jusqu'au
/// prochain chargement : une erreur de doigt se rattrape d'un appui.
class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key});

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  final _repository = sl<WatchRepository>();
  List<Product>? _items;
  int _page = 0;
  bool _hasMore = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(1);
  }

  Future<void> _load(int page) async {
    if (_busy) return;
    _busy = true;
    try {
      final res = await _repository.favorites(page: page);
      if (!mounted) return;
      setState(() {
        final known = page == 1 ? <Product>[] : _items!;
        final ids = {for (final p in known) p.id};
        _items = [...known, ...res.items.where((p) => !ids.contains(p.id))];
        _page = page;
        _hasMore = res.hasMore;
        _error = null;
      });
    } on AppException catch (e) {
      if (!mounted) return;
      if (_items == null) {
        setState(() => _error = e.message);
      } else {
        showSnack(context, e.message, error: true);
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _refresh() => Future.wait([_load(1), context.read<WatchCubit>().load()]);

  void _retry() {
    setState(() => _error = null);
    _load(1);
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Mes favoris')),
      body: _error != null
          ? ErrorView(message: _error!, onRetry: _retry)
          : items == null
          ? const LoadingView()
          : items.isEmpty
          ? EmptyView(
              icon: Icons.favorite_border_rounded,
              title: 'Aucun favori',
              message: 'Touchez le cœur d\'une pièce pour la retrouver ici et savoir quand son prix baisse.',
              action: FilledButton(
                onPressed: () => context.push(Routes.search),
                child: const Text('Chercher une pièce'),
              ),
            )
          : RefreshIndicator(
              onRefresh: _refresh,
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (_hasMore && n.metrics.extentAfter < 400) _load(_page + 1);
                  return false;
                },
                child: GridView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
                  gridDelegate: productGridDelegate(context),
                  itemCount: items.length,
                  itemBuilder: (_, i) => ProductCard(product: items[i]),
                ),
              ),
            ),
    );
  }
}
