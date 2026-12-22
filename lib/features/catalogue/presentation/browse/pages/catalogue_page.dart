import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/router/routes.dart';
import '../../../../../app/theme/app_colors.dart';
import '../../../../../core/di/injection.dart';
import '../../../../../shared/widgets/app_network_image.dart';
import '../../../../../shared/widgets/soft_card.dart';
import '../../../../../shared/widgets/state_views.dart';
import '../../../../account/presentation/widgets/account_widgets.dart' show vehicleDisplayTitle;
import '../../../domain/entities/product_query.dart';
import '../../../../../core/config/features.dart';
import '../../search/widgets/search_assist_views.dart' show VinRow;
import '../bloc/catalogue_brands_cubit.dart';
import '../widgets/browse_widgets.dart';

/// Onglet Catalogue : recherche par référence, raccourcis (mon véhicule, pièces universelles), marques.
class CataloguePage extends StatelessWidget {
  const CataloguePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(create: (_) => CatalogueBrandsCubit(sl(), sl())..load(), child: const _CatalogueView());
  }
}

class _CatalogueView extends StatelessWidget {
  const _CatalogueView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: BlocBuilder<CatalogueBrandsCubit, CatalogueBrandsState>(
        builder: (context, state) {
          final cubit = context.read<CatalogueBrandsCubit>();
          return RefreshIndicator(
            onRefresh: () => cubit.load(forceRefresh: true),
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverToBoxAdapter(
                  child: CatalogueHeader(
                    title: 'Catalogue',
                    subtitle: state.brands.isEmpty
                        ? null
                        : '${state.brands.length} marques · pièces neuves et d\'occasion',
                    // Filtre les marques en direct ; « Rechercher » ouvre la recherche de pièces.
                    child: CatalogueSearchField(
                      hint: 'Rechercher une marque',
                      onChanged: cubit.search,
                      onSubmitted: (v) => _openSearch(context, v),
                    ),
                  ),
                ),
                ..._body(context, state, cubit),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Recherche principale de pièces (référence, désignation…) avec le texte saisi.
  void _openSearch(BuildContext context, String text) {
    final q = text.trim();
    context.push(q.isEmpty ? Routes.search : Routes.searchFor(ProductQuery(search: q)));
  }

  List<Widget> _body(BuildContext context, CatalogueBrandsState state, CatalogueBrandsCubit cubit) {
    if (state.status.isFailure && state.brands.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: ErrorView(
            message: state.error ?? 'Chargement impossible.',
            onRetry: () => cubit.load(forceRefresh: true),
          ),
        ),
      ];
    }
    if (state.brands.isEmpty && !state.status.isSuccess) {
      return const [SliverFillRemaining(hasScrollBody: false, child: LoadingView())];
    }
    if (state.brands.isEmpty) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyView(icon: Icons.directions_car_outlined, title: 'Le catalogue arrive bientôt'),
        ),
      ];
    }
    final brands = state.visible;
    final garage = state.garage;
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 14),
        sliver: SliverList.list(
          children: [
            if (Features.vinSearch || garage != null || state.universalCount > 0) ...[
              SoftCard(
                child: Column(
                  children: [
                    if (Features.vinSearch) VinRow(divider: garage != null || state.universalCount > 0),
                    if (garage != null)
                      PlainRow(
                        leading: RowThumb(
                          color: AppColors.brand,
                          child: AppNetworkImage(
                            garage.model.thumbnailUrl ?? garage.vehicle.thumbnailUrl,
                            placeholderIcon: Icons.directions_car_outlined,
                          ),
                        ),
                        title: vehicleDisplayTitle(garage.vehicle),
                        subtitle:
                            'Mon véhicule${garage.vehicle.year != null ? ' · ${garage.vehicle.year}' : ''} · ${partsCount(garage.model.productCount)}',
                        divider: state.universalCount > 0,
                        onTap: () => context.go(Routes.catalogueModel(garage.brand.id, garage.model.id)),
                      ),
                    if (state.universalCount > 0)
                      PlainRow(
                        leading: RowThumb(
                          color: AppColors.orangeSoft,
                          child: Icon(Icons.all_inclusive_rounded, color: AppColors.orangeDark),
                        ),
                        title: 'Pièces universelles',
                        subtitle: '${partsCount(state.universalCount)} · huiles, ampoules, balais…',
                        divider: false,
                        onTap: () =>
                            context.push(Uri(path: Routes.search, queryParameters: {'universel': '1'}).toString()),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
          child: Semantics(
            header: true,
            child: Text(
              state.query.trim().isEmpty ? 'Marques' : 'Marques « ${state.query.trim()} »',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
            ),
          ),
        ),
      ),
      if (brands.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: SoftCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  Text(
                    'Aucune marque « ${state.query.trim()} »',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: () => _openSearch(context, state.query),
                    icon: const Icon(Icons.search_rounded),
                    label: Text('Chercher « ${state.query.trim()} » dans les pièces'),
                  ),
                ],
              ),
            ),
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 124,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
            ),
            itemCount: brands.length,
            itemBuilder: (_, i) =>
                BrandLogoTile(brand: brands[i], onTap: () => context.go(Routes.catalogueBrand(brands[i].id))),
          ),
        ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 28),
        sliver: SliverList.list(
          children: [
            SoftCard(
              child: PlainRow(
                leading: RowThumb(child: Icon(Icons.support_agent_outlined, color: AppColors.ink)),
                title: 'Marque ou pièce introuvable ?',
                subtitle: 'Allô Kickas la cherche pour vous',
                divider: false,
                onTap: () => context.go(Routes.messages),
              ),
            ),
          ],
        ),
      ),
    ];
  }
}
