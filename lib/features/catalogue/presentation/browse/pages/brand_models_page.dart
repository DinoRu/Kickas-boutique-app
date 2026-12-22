import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/router/routes.dart';
import '../../../../../app/theme/app_colors.dart';
import '../../../../../core/di/injection.dart';
import '../../../../../shared/widgets/brand_mark.dart';
import '../../../../../shared/widgets/soft_card.dart';
import '../../../../../shared/widgets/state_views.dart';
import '../bloc/brand_models_cubit.dart';
import '../widgets/browse_widgets.dart';

/// Catalogue, étape 2 : les modèles de la marque.
class BrandModelsPage extends StatelessWidget {
  const BrandModelsPage({super.key, required this.brandId});

  final String brandId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      key: ValueKey(brandId),
      create: (_) => BrandModelsCubit(sl(), brandId)..load(),
      child: const _BrandModelsView(),
    );
  }
}

class _BrandModelsView extends StatefulWidget {
  const _BrandModelsView();

  @override
  State<_BrandModelsView> createState() => _BrandModelsViewState();
}

class _BrandModelsViewState extends State<_BrandModelsView> {
  String _filter = '';

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BrandModelsCubit, BrandModelsState>(
      builder: (context, state) {
        final cubit = context.read<BrandModelsCubit>();
        final brand = state.brand;
        final name = brand == null ? 'Modèles' : brandDisplayName(brand.name);
        final all = state.models;
        final q = _filter.trim().toLowerCase();
        final models = q.isEmpty ? all : all.where((m) => m.name.toLowerCase().contains(q)).toList();
        String brandSearch([String text = '']) => Uri(
          path: Routes.search,
          queryParameters: {'marque': brand!.id, if (text.trim().isNotEmpty) 'q': text.trim()},
        ).toString();
        return Scaffold(
          backgroundColor: AppColors.background,
          body: RefreshIndicator(
            onRefresh: () => cubit.load(forceRefresh: true),
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverToBoxAdapter(
                  child: CatalogueHeader(
                    back: true,
                    title: name,
                    subtitle: brand == null
                        ? null
                        : '${all.length} modèle${all.length > 1 ? 's' : ''} · ${partsCount(brand.productCount)}',
                    leading: brand == null
                        ? null
                        : RowThumb(
                            child: BrandMark(name: brand.name, logoUrl: brand.logoUrl, size: 30),
                          ),
                    // Filtre les modèles en direct ; « Rechercher » cherche la pièce dans la marque.
                    child: brand == null
                        ? null
                        : CatalogueSearchField(
                            hint: 'Rechercher un modèle $name',
                            onChanged: (v) => setState(() => _filter = v),
                            onSubmitted: (v) => context.push(brandSearch(v)),
                          ),
                  ),
                ),
                if (brand == null)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: state.status.isFailure
                        ? ErrorView(
                            message: state.error ?? 'Chargement impossible.',
                            onRetry: () => cubit.load(forceRefresh: true),
                          )
                        : const LoadingView(),
                  )
                else ...[
                  SliverToBoxAdapter(
                    child: CatalogueTrail(steps: [('Catalogue', () => context.go(Routes.catalogue)), (name, null)]),
                  ),
                  if (all.isEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                      sliver: SliverToBoxAdapter(
                        child: SoftCard(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              const Text(
                                'Aucun modèle pour le moment',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: () => context.push(brandSearch()),
                                child: Text('Voir les pièces $name'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else ...[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
                        child: Semantics(
                          header: true,
                          child: Text(
                            q.isEmpty ? 'Modèles' : 'Modèles « ${_filter.trim()} »',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
                          ),
                        ),
                      ),
                    ),
                    if (models.isEmpty)
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverToBoxAdapter(
                          child: SoftCard(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              children: [
                                Text(
                                  'Aucun modèle « ${_filter.trim()} »',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: AppColors.muted),
                                ),
                                const SizedBox(height: 10),
                                FilledButton.icon(
                                  onPressed: () => context.push(brandSearch(_filter)),
                                  icon: const Icon(Icons.search_rounded),
                                  label: Text('Chercher « ${_filter.trim()} » dans les pièces $name'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverGrid.builder(
                          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 210,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            // Photo + deux lignes de texte qui suivent la taille de police.
                            mainAxisExtent: 112 + MediaQuery.textScalerOf(context).scale(44),
                          ),
                          itemCount: models.length + (q.isEmpty ? 1 : 0),
                          itemBuilder: (_, i) {
                            if (q.isEmpty && i == 0) {
                              return ModelTile(
                                title: 'Toutes les pièces',
                                count: brand.productCount,
                                onTap: () => context.push(brandSearch()),
                              );
                            }
                            final m = models[q.isEmpty ? i - 1 : i];
                            return ModelTile(model: m, onTap: () => context.go(Routes.catalogueModel(brand.id, m.id)));
                          },
                        ),
                      ),
                  ],
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(10, 14, 10, 28),
                    sliver: SliverToBoxAdapter(
                      child: SoftCard(
                        child: PlainRow(
                          leading: RowThumb(child: Icon(Icons.support_agent_outlined, color: AppColors.ink)),
                          title: 'Votre modèle n\'y est pas ?',
                          subtitle: 'Allô Kickas cherche la pièce pour vous',
                          divider: false,
                          onTap: () => context.go(Routes.messages),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
