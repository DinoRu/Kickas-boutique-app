import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../auth/presentation/guest.dart';
import '../../../../../app/router/routes.dart';
import '../../../../../app/theme/app_colors.dart';
import '../../../../../core/config/env.dart';
import '../../../../../core/di/injection.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../shared/widgets/state_views.dart';
import '../../../../cart/domain/entities/checkout.dart';
import '../../../../cart/presentation/bloc/cart_bloc.dart';
import '../../../domain/entities/product.dart';
import '../../../domain/entities/product_detail.dart';
import '../../widgets/product_card.dart';
import '../bloc/product_detail_cubit.dart';
import '../bloc/reviews_list_cubit.dart';
import '../widgets/ask_seller_sheet.dart';
import '../widgets/detail_sections.dart';
import '../widgets/product_header.dart';
import '../widgets/product_skeleton.dart';
import '../widgets/purchase_bar.dart';

class ProductPage extends StatelessWidget {
  const ProductPage({super.key, required this.productId, this.preview});

  final String productId;

  /// Carte de la liste, si on vient d'une liste (affichage immédiat).
  final Product? preview;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProductDetailCubit(sl(), sl(), productId, preview: preview)..load(),
      child: const _ProductView(),
    );
  }
}

class _ProductView extends StatefulWidget {
  const _ProductView();

  @override
  State<_ProductView> createState() => _ProductViewState();
}

class _ProductViewState extends State<_ProductView> {
  final _scroll = ScrollController();
  final _detailsKey = GlobalKey();
  final _reviewsKey = GlobalKey();
  final _fitmentsKey = GlobalKey();
  final _similarKey = GlobalKey();

  /// Onglet actif ; suit le défilement, sauf pendant un défilement lancé par un onglet.
  int _tab = 0;
  bool _jumping = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_syncTab);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Onglets : (libellé, section). Aperçu = haut de la fiche.
  List<(String, GlobalKey?)> _tabs(ProductDetailState state) => [
    ('Aperçu', null),
    if (state.detail != null) ('Détails', _detailsKey),
    if (state.detail != null) ('Avis', _reviewsKey),
    if (state.similar.isNotEmpty) ('Recommandé', _similarKey),
  ];

  /// Hauteur de la barre repliée (barre d'état + barre + onglets) qui recouvre le contenu.
  double get _pinned => MediaQuery.paddingOf(context).top + kToolbarHeight + productTabsHeight;

  /// Dernière position connue de chaque section : la liste ne garde pas les sections éloignées.
  final _known = <GlobalKey, double>{};

  /// Défilement qui amène la section juste sous la barre repliée.
  double? _offsetOf(GlobalKey? key) {
    if (key == null) return 0;
    if (!_scroll.hasClients) return null;
    final box = key.currentContext?.findRenderObject();
    if (box == null) return _known[key];
    // Position réelle de la section dans la vue, sous la barre repliée.
    final viewport = RenderAbstractViewport.of(box);
    if (box is! RenderBox) return _known[key];
    final dy = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
    return _known[key] = (_scroll.offset + dy - _pinned).clamp(0.0, _scroll.position.maxScrollExtent);
  }

  /// Comme [_offsetOf], mais fait défiler par pas jusqu'à ce que la section soit construite.
  Future<double?> _locate(GlobalKey? key) async {
    var target = _offsetOf(key);
    final viewport = _scroll.position.viewportDimension;
    while (target == null && _scroll.offset < _scroll.position.maxScrollExtent) {
      _scroll.jumpTo((_scroll.offset + viewport * 0.8).clamp(0.0, _scroll.position.maxScrollExtent));
      await WidgetsBinding.instance.endOfFrame;
      target = _offsetOf(key);
    }
    return target;
  }

  /// Défile jusqu'à la section ; recale à l'arrivée, car les sections au-dessus
  /// se construisent pendant le défilement et décalent la position estimée.
  Future<void> _reveal(GlobalKey? key, {int duration = 380}) async {
    final target = await _locate(key);
    if (target == null || !mounted) return;
    await _scroll.animateTo(
      target,
      duration: Duration(milliseconds: duration),
      curve: Curves.easeOutCubic,
    );
    for (var i = 0; i < 3 && mounted; i++) {
      final fixed = _offsetOf(key);
      if (fixed == null || (fixed - _scroll.offset).abs() < 2) break;
      await _scroll.animateTo(fixed, duration: const Duration(milliseconds: 160), curve: Curves.easeOut);
    }
  }

  void _syncTab() {
    if (_jumping || !mounted) return;
    final tabs = _tabs(context.read<ProductDetailCubit>().state);
    var current = 0;
    for (var i = 0; i < tabs.length; i++) {
      final o = _offsetOf(tabs[i].$2);
      if (o != null && _scroll.offset >= o - 8) current = i;
    }
    if (current != _tab) setState(() => _tab = current);
  }

  Future<void> _goToTab(int i, ProductDetailState state) async {
    final tabs = _tabs(state);
    if (i >= tabs.length) return;
    setState(() {
      _tab = i;
      _jumping = true;
    });
    await _reveal(tabs[i].$2);
    _jumping = false;
  }

  Future<void> _scrollTo(GlobalKey key) => _reveal(key, duration: 350);

  void _share(Product p, Rect origin) {
    final url = '${Env.siteUrl}${Routes.product(p.id)}';
    SharePlus.instance.share(
      ShareParams(
        text: '${p.designation} — ${Fmt.price(p.priceTtc)} sur Kickas\n$url',
        subject: p.designation,
        sharePositionOrigin: origin,
      ),
    );
  }

  void _buyNow(ProductDetailState state) {
    final p = state.product!;
    pushSignedIn(
      context,
      Routes.buyNow(p.id, state.quantity),
      extra: BuyNowItem(
        productId: p.id,
        quantity: state.quantity,
        designation: p.designation,
        reference: p.reference,
        thumbnailUrl: p.thumbnailUrl,
        unitPriceTtc: state.unitPriceTtc,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<CartBloc, CartState>(
      listenWhen: (a, b) => b.notice != null && a.notice != b.notice,
      listener: (context, state) {
        final n = state.notice!;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(n.message),
              backgroundColor: n.isError ? AppColors.danger : AppColors.brand,
              behavior: SnackBarBehavior.floating,
              persist: false,
              action: n.isError
                  ? null
                  : SnackBarAction(label: 'Voir le panier', onPressed: () => context.go(Routes.cart)),
            ),
          );
      },
      child: BlocBuilder<ProductDetailCubit, ProductDetailState>(
        builder: (context, state) {
          final cubit = context.read<ProductDetailCubit>();
          final product = state.product;
          if (state.status.isFailure && product == null) {
            return Scaffold(
              appBar: AppBar(),
              body: ErrorView(message: state.error ?? '', onRetry: cubit.load),
            );
          }
          final detail = state.detail;
          final photos = detail != null && detail.photos.isNotEmpty
              ? detail.photos.map((p) => p.url).toList()
              : <String?>[product?.thumbnailUrl];

          return Scaffold(
            backgroundColor: AppColors.background,
            body: CustomScrollView(
              controller: _scroll,
              slivers: [
                ProductHeader(
                  productId: cubit.productId,
                  photos: photos,
                  title: product?.designation ?? '',
                  searchHint: product?.category,
                  onShare: product == null ? null : (origin) => _share(product, origin),
                  tabs: [for (final t in _tabs(state)) t.$1],
                  tabIndex: _tab.clamp(0, _tabs(state).length - 1),
                  onTab: (i) => _goToTab(i, state),
                ),
                if (product == null)
                  const SliverToBoxAdapter(child: ProductSkeleton())
                else
                  SliverList.list(
                    children: [
                      PriceSection(
                        product: product,
                        quantity: state.quantity,
                        maxQuantity: state.maxQuantity,
                        unitPriceTtc: state.unitPriceTtc,
                        onQuantity: cubit.setQuantity,
                        reviews: state.reviews,
                        onReviewsTap: () => _scrollTo(_reviewsKey),
                      ),
                      if (product.preorder)
                        PreorderNotice(
                          product: product,
                          onUrgent: () => showAskSellerSheet(
                            context,
                            productId: product.id,
                            productName: product.designation,
                            urgent: true,
                          ),
                        ),
                      if (state.compatibility != null)
                        CompatibilityBanner(
                          compatibility: state.compatibility!,
                          onSeeVehicles: detail?.fitments.isNotEmpty ?? false ? () => _scrollTo(_fitmentsKey) : null,
                        ),
                      if (state.status.isFailure)
                        DetailSection(
                          child: ErrorView(message: state.error ?? '', onRetry: cubit.load),
                        ),
                      if (detail == null && !state.status.isFailure) const ProductSkeleton(),
                      if (detail != null) ..._details(context, state, detail),
                    ],
                  ),
                if (state.similar.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: SimilarHeader(
                      key: _similarKey,
                      onSeeAll: () => context.push(
                        Uri(path: Routes.search, queryParameters: {'categorie': product!.category!}).toString(),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    sliver: SliverGrid.builder(
                      gridDelegate: productGridDelegate(context),
                      itemCount: state.similar.length,
                      // La pièce affichée est exclue : les animations Hero ont des tags uniques.
                      itemBuilder: (_, i) => ProductCard(product: state.similar[i]),
                    ),
                  ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
              ],
            ),
            bottomNavigationBar: product == null
                ? null
                : PurchaseBar(
                    product: product,
                    onAddToCart: () =>
                        context.read<CartBloc>().add(CartItemAdded(product.id, quantity: state.quantity)),
                    onBuyNow: () => _buyNow(state),
                    onAskSeller: () =>
                        showAskSellerSheet(context, productId: product.id, productName: product.designation),
                  ),
          );
        },
      ),
    );
  }

  List<Widget> _details(BuildContext context, ProductDetailState state, ProductDetail detail) {
    final p = detail.product;
    final reviews = state.reviews;
    return [
      QuickDetails(key: _detailsKey, rows: _quickRows(detail)),
      DeliverySection(product: p),
      if (detail.description?.trim().isNotEmpty ?? false)
        DetailSection(title: 'Description', child: ExpandableText(detail.description!.trim())),
      if (detail.conditionNotes?.trim().isNotEmpty ?? false)
        DetailSection(
          title: 'État de la pièce',
          child: Text(detail.conditionNotes!.trim(), style: const TextStyle(height: 1.45)),
        ),
      if (detail.fitments.isNotEmpty || p.isUniversal)
        DetailSection(
          key: _fitmentsKey,
          title: 'Véhicules compatibles',
          trailing: detail.fitments.length > 4
              ? TextButton(
                  onPressed: () => _showFitments(context, detail),
                  child: Text('Tout voir (${detail.fitments.length})'),
                )
              : null,
          child: p.isUniversal && detail.fitments.isEmpty
              ? const Text('Pièce universelle : convient à toutes les marques.')
              : FitmentList(fitments: detail.fitments, limit: 4),
        ),
      DetailSection(
        key: _reviewsKey,
        title: 'Avis clients',
        trailing: reviews != null && reviews.count > reviews.items.length
            ? TextButton(onPressed: () => _showReviews(context), child: Text('Voir les ${reviews.count}'))
            : null,
        child: reviews == null
            ? const SizedBox(height: 40, child: LoadingView())
            : reviews.isEmpty
            ? Text(
                'Pas encore d\'avis. Les clients qui ont reçu cette pièce peuvent la noter depuis leur commande.',
                style: TextStyle(color: AppColors.muted),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ReviewsSummary(reviews: reviews),
                  for (final r in reviews.items) ReviewTile(review: r),
                ],
              ),
      ),
      DetailSection(
        child: Row(
          children: [
            DetailIcon(Icons.support_agent_outlined, color: AppColors.ink),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Un doute sur la compatibilité ?', style: TextStyle(fontWeight: FontWeight.w800)),
                  Text(
                    'Allô Kickas vous répond, en général dans l\'heure.',
                    style: TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => showAskSellerSheet(context, productId: p.id, productName: p.designation),
              child: const Text('Demander'),
            ),
          ],
        ),
      ),
    ];
  }

  /// Détails rapides : identité de la pièce, puis les caractéristiques du vendeur.
  List<ProductSpec> _quickRows(ProductDetail detail) {
    final p = detail.product;
    return [
      ProductSpec('Référence', p.reference),
      if (p.manufacturer != null) ProductSpec('Marque', p.manufacturer!),
      if (p.category != null) ProductSpec('Catégorie', p.category!),
      ProductSpec('État', p.condition.label + (p.conditionGrade != null ? ' · grade ${p.conditionGrade}' : '')),
      if (p.warrantyDays != null) ProductSpec('Garantie', warrantyLabel(p.warrantyDays!)),
      if (p.isUniversal) const ProductSpec('Compatibilité', 'Universelle'),
      ...detail.specs,
    ];
  }

  void _showFitments(BuildContext context, ProductDetail detail) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.92,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text(
              '${detail.fitments.length} véhicules compatibles',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            FitmentList(fitments: detail.fitments),
          ],
        ),
      ),
    );
  }

  void _showReviews(BuildContext context) {
    final productId = context.read<ProductDetailCubit>().productId;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => BlocProvider(
        create: (_) => ReviewsListCubit(sl(), productId)..load(),
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.75,
          maxChildSize: 0.95,
          builder: (_, controller) => BlocBuilder<ReviewsListCubit, ReviewsListState>(
            builder: (context, s) {
              if (s.status.isFailure) {
                return ErrorView(message: s.error ?? '', onRetry: context.read<ReviewsListCubit>().load);
              }
              if (!s.status.isSuccess) return const LoadingView();
              return ListView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  ReviewsSummary(reviews: s.reviews),
                  for (final r in s.reviews.items) ReviewTile(review: r),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
