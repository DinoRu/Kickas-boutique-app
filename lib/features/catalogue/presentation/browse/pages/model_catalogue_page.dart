import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/router/routes.dart';
import '../../../../../app/theme/app_colors.dart';
import '../../../../../core/bloc/load_status.dart';
import '../../../../../core/di/injection.dart';
import '../../../../../shared/widgets/app_network_image.dart';
import '../../../../../shared/widgets/brand_mark.dart';
import '../../../../../shared/widgets/state_views.dart';
import '../../../domain/entities/catalogue_facets.dart';
import '../../../domain/entities/product.dart';
import '../../../domain/entities/product_query.dart';
import '../../search/bloc/product_search_bloc.dart';
import '../../widgets/product_card.dart';
import '../bloc/model_catalogue_cubit.dart';
import '../widgets/browse_widgets.dart';

/// Catalogue, étape 3 : les pièces compatibles avec le modèle choisi.
class ModelCataloguePage extends StatelessWidget {
  const ModelCataloguePage({super.key, required this.brandId, required this.modelId});

  final String brandId;
  final String modelId;

  @override
  Widget build(BuildContext context) {
    final query = ProductQuery(vehicleModelId: modelId);
    return MultiBlocProvider(
      key: ValueKey(modelId),
      providers: [
        BlocProvider(
          create: (_) => ModelCatalogueCubit(sl(), brandId: brandId, modelId: modelId)..load(),
        ),
        BlocProvider(create: (_) => ProductSearchBloc(sl(), initial: query)..add(SearchQueryReplaced(query))),
      ],
      child: const _ModelCatalogueView(),
    );
  }
}

class _ModelCatalogueView extends StatelessWidget {
  const _ModelCatalogueView();

  @override
  Widget build(BuildContext context) {
    final header = context.watch<ModelCatalogueCubit>().state;
    final search = context.read<ProductSearchBloc>();
    final brandName = header.brand == null ? '' : brandDisplayName(header.brand!.name);
    final modelName = header.model?.name ?? '';
    final title = [brandName, modelName].where((s) => s.isNotEmpty).join(' ');
    return Scaffold(
      backgroundColor: AppColors.background,
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 600) {
            search.add(const SearchNextPageRequested());
          }
          return false;
        },
        child: RefreshIndicator(
          edgeOffset: 120,
          onRefresh: () async => search.add(const SearchRefreshed()),
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(
                child: CatalogueHeader(
                  back: true,
                  title: title.isEmpty ? 'Pièces' : title,
                  subtitle: header.model == null
                      ? null
                      : '${partsCount(header.model!.productCount)} compatible${header.model!.productCount > 1 ? 's' : ''}',
                  leading: header.model == null
                      ? null
                      : RowThumb(
                          width: 64,
                          child: AppNetworkImage(
                            header.model!.thumbnailUrl ?? header.model!.photoUrl,
                            placeholderIcon: Icons.directions_car_outlined,
                          ),
                        ),
                  child: CatalogueSearchField(
                    hint: modelName.isEmpty ? 'Rechercher une pièce' : 'Rechercher dans les pièces $modelName',
                    onChanged: (v) => search.add(SearchTextChanged(v)),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: CatalogueTrail(
                  steps: [
                    ('Catalogue', () => context.go(Routes.catalogue)),
                    if (header.brand != null) (brandName, () => context.go(Routes.catalogueBrand(header.brand!.id))),
                    (modelName.isEmpty ? 'Pièces' : modelName, null),
                  ],
                ),
              ),
              if (header.model?.photoCredit != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Text(
                      header.model!.photoCredit!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10.5, color: AppColors.muted),
                    ),
                  ),
                ),
              if (header.categories.isNotEmpty)
                SliverToBoxAdapter(
                  child: _CategoryRow(categories: header.categories, total: header.model?.productCount),
                ),
              const SliverToBoxAdapter(child: _FilterChips()),
              const _Results(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Catégories du modèle, « Toutes » en premier ; la catégorie choisie filtre la grille.
class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.categories, required this.total});

  final List<CategoryCard> categories;
  final int? total;

  @override
  Widget build(BuildContext context) {
    final selected = context.select<ProductSearchBloc, String?>((b) => b.state.query.category);
    final bloc = context.read<ProductSearchBloc>();
    void pick(String? c) => bloc.add(SearchQueryReplaced(bloc.state.query.copyWith(category: () => c)));
    return SizedBox(
      height: 12 + MediaQuery.textScalerOf(context).scale(42),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        scrollDirection: Axis.horizontal,
        itemCount: categories.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          if (i == 0) {
            return _CategoryChip(label: 'Toutes', count: total, selected: selected == null, onTap: () => pick(null));
          }
          final c = categories[i - 1];
          return _CategoryChip(
            label: c.name,
            count: c.productCount,
            selected: selected == c.name,
            onTap: () => pick(selected == c.name ? null : c.name),
          );
        },
      ),
    );
  }
}

/// Catégorie : nom et nombre de pièces ; la catégorie choisie est sur fond sombre.
class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.label, required this.selected, required this.onTap, this.count});

  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$label${count != null ? ', $count pièces' : ''}',
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.brand : Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : AppColors.ink,
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    '$count',
                    style: TextStyle(fontSize: 13, color: selected ? AppColors.borderStrong : AppColors.muted),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterChips extends StatelessWidget {
  const _FilterChips();

  @override
  Widget build(BuildContext context) {
    final q = context.select<ProductSearchBloc, ProductQuery>((b) => b.state.query);
    final bloc = context.read<ProductSearchBloc>();
    void replace(ProductQuery next) => bloc.add(SearchQueryReplaced(next));
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          FilterChip(
            label: const Text('En stock'),
            selected: q.inStock == true,
            onSelected: (v) => replace(q.copyWith(inStock: () => v ? true : null)),
          ),
          for (final c in PartCondition.values) ...[
            const SizedBox(width: 8),
            FilterChip(
              label: Text(c.label),
              selected: q.condition == c,
              onSelected: (v) => replace(q.copyWith(condition: () => v ? c : null)),
            ),
          ],
        ],
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<ProductSearchBloc>().state;
    final bloc = context.read<ProductSearchBloc>();
    if (state.status.isLoading || state.status == LoadStatus.initial) {
      return const SliverToBoxAdapter(
        child: Padding(padding: EdgeInsets.all(40), child: LoadingView()),
      );
    }
    if (state.status.isFailure) {
      return SliverToBoxAdapter(
        child: ErrorView(message: state.error ?? '', onRetry: () => bloc.add(const SearchRefreshed())),
      );
    }
    if (state.items.isEmpty) {
      final q = state.query;
      final filtered = q.search != null || q.category != null || q.inStock != null || q.condition != null;
      return SliverToBoxAdapter(
        child: EmptyView(
          icon: Icons.search_off,
          title: 'Aucune pièce trouvée',
          message: 'Nous pouvons la trouver pour vous : écrivez-nous avec la référence ou une photo.',
          action: Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              if (filtered)
                OutlinedButton(
                  onPressed: () => bloc.add(SearchQueryReplaced(ProductQuery(vehicleModelId: q.vehicleModelId))),
                  child: const Text('Effacer les filtres'),
                ),
              FilledButton.icon(
                onPressed: () => context.go(Routes.messages),
                icon: const Icon(Icons.support_agent_outlined),
                label: const Text('Demander la pièce'),
              ),
            ],
          ),
        ),
      );
    }
    return SliverMainAxisGroup(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          sliver: SliverToBoxAdapter(
            child: Text(
              '${state.total} pièce${state.total > 1 ? 's' : ''}${state.query.category != null ? ' · ${state.query.category}' : ''}',
              style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverGrid.builder(
            gridDelegate: productGridDelegate(context),
            itemCount: state.items.length,
            itemBuilder: (_, i) => ProductCard(product: state.items[i]),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            child: state.loadingMore ? const LoadingView() : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }
}
