import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/router/routes.dart';
import '../../../../../app/theme/app_colors.dart';
import '../../../../../core/config/features.dart';
import '../../../../../core/di/injection.dart';
import '../../../../../shared/widgets/state_views.dart';
import '../../../../location/presentation/bloc/location_cubit.dart';
import '../../../../statuses/presentation/bloc/statuses_cubit.dart';
import '../../../../statuses/presentation/widgets/status_strip.dart';
import '../../../../videos/presentation/bloc/video_feed_cubit.dart';
import '../../../../videos/presentation/widgets/video_strip.dart';
import '../../search/widgets/product_filters_sheet.dart';
import '../../widgets/product_card.dart';
import '../bloc/home_cubit.dart';
import '../widgets/category_strip.dart';
import '../widgets/home_header.dart';
import '../widgets/home_sections.dart';
import '../widgets/promo_carousel.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => HomeCubit(sl(), sl(), sl())..load()),
        if (Features.videos) BlocProvider(create: (_) => VideoFeedCubit(sl())..load()),
      ],
      child: const _HomeView(),
    );
  }
}

class _HomeView extends StatelessWidget {
  const _HomeView();

  // La recherche s'ouvre par-dessus l'accueil : le retour y ramène.
  void _search(BuildContext context, [Map<String, String> params = const {}]) =>
      context.push(Uri(path: Routes.search, queryParameters: params.isEmpty ? null : params).toString());

  Future<void> _filters(BuildContext context) async {
    final q = await showProductFilters(context);
    if (q != null && context.mounted) context.push(Routes.searchFor(q));
  }

  List<Promo> _promos(BuildContext context) {
    final location = context.select((LocationCubit c) => c.state.location);
    final where = location == null
        ? 'Abidjan'
        : location.area.isNotEmpty
        ? location.area
        : location.city;
    return [
      Promo(
        title: 'Livrée en 24 h à $where',
        text: 'Pièces en stock expédiées le jour même, ou à retirer en point relais.',
        cta: 'Voir le stock',
        icon: Icons.local_shipping_rounded,
        colors: [AppColors.orangeDark, AppColors.orange],
        onTap: () => _search(context),
      ),
      Promo(
        title: 'Garages et flottes : prix pro',
        text: 'Tarifs dégressifs par quantité, facture au nom de votre entreprise.',
        cta: 'Devenir pro',
        icon: Icons.handyman_rounded,
        colors: [AppColors.pro, AppColors.brandSoft],
        onTap: () => context.push(Routes.pro),
      ),
      Promo(
        title: 'Payez comme vous voulez',
        text: 'Wave, Orange Money, ou en espèces au retrait ou à la livraison.',
        cta: 'Commander',
        icon: Icons.account_balance_wallet_rounded,
        colors: [AppColors.greenDark, AppColors.green],
        onTap: () => _search(context),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final promos = _promos(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: BlocBuilder<HomeCubit, HomeState>(
        builder: (context, state) {
          final cubit = context.read<HomeCubit>();
          final topInset = MediaQuery.paddingOf(context).top + HomeHeader.searchBarHeight;
          return RefreshIndicator(
            edgeOffset: topInset,
            onRefresh: () async {
              await Future.wait([
                cubit.load(refresh: true),
                context.read<LocationCubit>().load(),
                if (Features.statuses) context.read<StatusesCubit>().load(),
                if (Features.videos) context.read<VideoFeedCubit>().load(),
              ]);
            },
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 600) {
                  cubit.loadMore();
                }
                return false;
              },
              child: CustomScrollView(
                slivers: [
                  HomeHeader(
                    onSearch: () => _search(context),
                    onFilters: () => _filters(context),
                    onNotifications: () => context.push(Routes.notifications),
                  ),
                  if (state.status.isFailure && state.feed.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: ErrorView(message: state.error ?? '', onRetry: cubit.load),
                    )
                  else if (!state.status.isSuccess && state.feed.isEmpty)
                    const SliverFillRemaining(hasScrollBody: false, child: LoadingView())
                  else ...[
                    if (Features.statuses) const SliverToBoxAdapter(child: StatusStrip()),
                    SliverToBoxAdapter(
                      child: VehicleCard(
                        vehicle: state.vehicle,
                        onTap: () {
                          final v = state.vehicle;
                          if (v?.vehicleModelId == null) {
                            context.go(Routes.account);
                          } else {
                            _search(context, {'modele': v!.vehicleModelId!, if (v.year != null) 'annee': '${v.year}'});
                          }
                        },
                      ),
                    ),
                    if (state.activeOrder != null)
                      SliverToBoxAdapter(
                        child: ActiveOrderCard(
                          order: state.activeOrder!,
                          onTap: () => context.push(Routes.order(state.activeOrder!.id)),
                        ),
                      ),
                    if (state.facets.cards.isNotEmpty) ...[
                      const SliverToBoxAdapter(child: HomeSectionTitle('Catégories')),
                      SliverToBoxAdapter(
                        child: CategoryStrip(
                          categories: state.facets.cards,
                          onCategory: (c) => _search(context, {'categorie': c}),
                          onAll: () => _search(context),
                        ),
                      ),
                    ],
                    if (Features.videos) const SliverToBoxAdapter(child: VideoStrip()),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 20),
                        child: PromoCarousel(promos: promos),
                      ),
                    ),
                    if (state.facets.brands.isNotEmpty) ...[
                      SliverToBoxAdapter(
                        child: HomeSectionTitle(
                          'Marques',
                          subtitle: 'Pièces pour les véhicules de ces marques',
                          action: 'Tout voir',
                          onAction: () => context.go(Routes.catalogue),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: BrandRail(
                          brands: state.facets.brandsByStock,
                          onBrand: (b) => context.go(Routes.catalogueBrand(b.id)),
                        ),
                      ),
                    ],
                    if (state.vehicle != null && state.forVehicle.isNotEmpty) ...[
                      SliverToBoxAdapter(
                        child: HomeSectionTitle(
                          'Pour votre ${state.vehicle!.modelName}',
                          subtitle: 'Compatibles avec votre véhicule',
                          action: 'Tout voir',
                          onAction: () => _search(context, {
                            'modele': state.vehicle!.vehicleModelId!,
                            if (state.vehicle!.year != null) 'annee': '${state.vehicle!.year}',
                          }),
                        ),
                      ),
                      SliverToBoxAdapter(child: ProductRail(products: state.forVehicle)),
                    ],
                    const SliverToBoxAdapter(child: TrustStrip()),
                    SliverToBoxAdapter(
                      child: HomeSectionTitle(
                        'Disponibles tout de suite',
                        subtitle: 'En stock, expédiées sous 24 h',
                        action: 'Tout voir',
                        onAction: () => _search(context),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: SliverGrid.builder(
                        gridDelegate: productGridDelegate(context),
                        itemCount: state.feed.length,
                        itemBuilder: (_, i) => ProductCard(product: state.feed[i]),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                        child: state.loadingMore
                            ? const Center(child: CircularProgressIndicator())
                            : !state.feedHasMore && state.feed.isNotEmpty
                            ? Center(
                                child: Text(
                                  'Vous avez tout vu. Cherchez une pièce précise avec la recherche.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: AppColors.muted),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
