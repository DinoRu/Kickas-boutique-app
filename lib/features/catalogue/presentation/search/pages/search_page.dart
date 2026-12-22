import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../app/router/routes.dart';
import '../../../../../app/theme/app_colors.dart';
import '../../../../../core/bloc/load_status.dart';
import '../../../../../core/di/injection.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../shared/widgets/app_network_image.dart';
import '../../../../../shared/widgets/badge_chip.dart';
import '../../../../../shared/widgets/brand_mark.dart';
import '../../../../../shared/widgets/state_views.dart';
import '../../../domain/entities/product.dart';
import '../../../domain/entities/product_query.dart';
import '../../widgets/product_card.dart';
import '../bloc/product_search_bloc.dart';
import '../bloc/search_assist_cubit.dart';
import '../widgets/product_filters_sheet.dart';
import '../widgets/search_assist_views.dart';

class SearchPage extends StatelessWidget {
  const SearchPage({super.key, this.initial = const ProductQuery()});

  final ProductQuery initial;

  @override
  Widget build(BuildContext context) {
    // La clé recrée les blocs quand on arrive avec d'autres critères (lien, catégorie de l'accueil).
    // Sans critère, rien n'est chargé : on affiche l'écran de départ, pas tout le catalogue.
    return MultiBlocProvider(
      key: ValueKey(initial),
      providers: [
        BlocProvider(
          create: (_) {
            final bloc = ProductSearchBloc(sl(), initial: initial);
            if (!initial.isEmpty) bloc.add(SearchQueryReplaced(initial));
            return bloc;
          },
        ),
        BlocProvider(create: (_) => SearchAssistCubit(sl(), sl(), sl())..load()),
      ],
      child: _SearchView(initialText: initial.search ?? ''),
    );
  }
}

class _SearchView extends StatefulWidget {
  const _SearchView({required this.initialText});

  final String initialText;

  @override
  State<_SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<_SearchView> {
  late final _text = TextEditingController(text: widget.initialText);
  final _focus = FocusNode();
  final _scroll = ScrollController();

  /// Résultats en liste compacte (par défaut, plus rapide à parcourir) ou en grille de photos.
  bool _grid = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.hasClients && _scroll.position.extentAfter < 600) {
        context.read<ProductSearchBloc>().add(const SearchNextPageRequested());
      }
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  ProductSearchBloc get _bloc => context.read<ProductSearchBloc>();

  void _replace(ProductQuery q) => _bloc.add(SearchQueryReplaced(q));

  /// Recherche validée (clavier, suggestion, recherche récente) : on garde les filtres en cours.
  void _submit(String text) {
    final t = text.trim();
    _text.value = TextEditingValue(
      text: t,
      selection: TextSelection.collapsed(offset: t.length),
    );
    _focus.unfocus();
    if (t.isNotEmpty) context.read<SearchAssistCubit>().remember(t);
    _replace(_bloc.state.query.copyWith(search: () => t.isEmpty ? null : t));
  }

  /// Critères complets (véhicule, catégorie) : remplacent la recherche en cours.
  void _apply(ProductQuery q) {
    final t = q.search ?? '';
    _text.value = TextEditingValue(
      text: t,
      selection: TextSelection.collapsed(offset: t.length),
    );
    _focus.unfocus();
    if (t.isNotEmpty) context.read<SearchAssistCubit>().remember(t);
    _replace(q);
  }

  void _clearText() {
    _text.clear();
    context.read<SearchAssistCubit>().type('');
    final q = _bloc.state.query;
    if (q.search != null) _replace(q.copyWith(search: () => null));
    _focus.requestFocus();
  }

  Future<void> _openFilters(ProductQuery q) async {
    final picked = await showProductFilters(context, initial: q);
    if (picked != null) _replace(picked);
  }

  Future<void> _pickCategory(ProductQuery q) async {
    final cats = context.read<SearchAssistCubit>().state.categories.map((c) => c.name).toList();
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: const Text('Toutes les catégories'), onTap: () => Navigator.pop(context, '')),
            for (final c in cats)
              ListTile(
                title: Text(c),
                trailing: q.category == c ? Icon(Icons.check, color: AppColors.green) : null,
                onTap: () => Navigator.pop(context, c),
              ),
          ],
        ),
      ),
    );
    if (picked != null) {
      _replace(q.copyWith(category: () => picked.isEmpty ? null : picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        titleSpacing: 0,
        toolbarHeight: 64,
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        // Ouverte depuis un lien (rien en dessous) : le retour mène à l'accueil.
        leading: IconButton(
          tooltip: 'Retour',
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.canPop() ? context.pop() : context.go(Routes.home),
        ),
        title: Padding(
          padding: const EdgeInsets.only(right: 14),
          child: TextField(
            controller: _text,
            focusNode: _focus,
            autofocus: widget.initialText.isEmpty,
            textInputAction: TextInputAction.search,
            textCapitalization: TextCapitalization.none,
            onChanged: (v) => context.read<SearchAssistCubit>().type(v),
            onSubmitted: _submit,
            style: const TextStyle(fontSize: 16),
            decoration: InputDecoration(
              hintText: 'Référence, pièce, véhicule…',
              prefixIcon: Icon(Icons.search_rounded, color: AppColors.muted),
              filled: true,
              fillColor: AppColors.background,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.orange, width: 1.4),
              ),
              suffixIcon: ValueListenableBuilder(
                valueListenable: _text,
                builder: (_, v, _) => v.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        tooltip: 'Effacer',
                        icon: Icon(Icons.cancel_rounded, size: 20, color: AppColors.muted),
                        onPressed: _clearText,
                      ),
              ),
            ),
          ),
        ),
      ),
      body: BlocBuilder<ProductSearchBloc, ProductSearchState>(
        builder: (context, state) {
          final q = state.query;
          return ValueListenableBuilder(
            valueListenable: _text,
            builder: (context, value, _) {
              final typed = value.text.trim();
              // Saisie pas encore validée : suggestions, pas de résultats.
              if (typed.isNotEmpty && typed != (q.search ?? '')) {
                return SearchSuggestionsView(onSearch: _submit, onQuery: _apply);
              }
              if (q.isEmpty) return SearchStartView(onSearch: _submit, onQuery: _apply);
              return Column(
                children: [
                  _Toolbar(
                    state: state,
                    grid: _grid,
                    onGrid: (v) => setState(() => _grid = v),
                    onFilters: () => _openFilters(q),
                  ),
                  _FilterRow(query: q, onReplace: _replace, onCategory: _pickCategory),
                  Expanded(
                    child: _Results(state: state, scroll: _scroll, grid: _grid),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// Bandeau des résultats : nombre de pièces, filtres, liste ou grille.
class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.state, required this.grid, required this.onGrid, required this.onFilters});

  final ProductSearchState state;
  final bool grid;
  final ValueChanged<bool> onGrid;
  final VoidCallback onFilters;

  @override
  Widget build(BuildContext context) {
    final n = state.query.filterCount;
    final ready = state.status.isSuccess;
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(16, 0, 6, 0),
      height: 48,
      child: Row(
        children: [
          Expanded(
            child: Text(
              ready ? '${state.total} résultat${state.total > 1 ? 's' : ''}' : 'Recherche…',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.ink),
            ),
          ),
          TextButton.icon(
            onPressed: onFilters,
            style: TextButton.styleFrom(foregroundColor: n > 0 ? AppColors.orangeDark : AppColors.ink),
            icon: const Icon(Icons.tune_rounded, size: 20),
            label: Text(n == 0 ? 'Filtres' : 'Filtres ($n)'),
          ),
          IconButton(
            tooltip: grid ? 'Afficher en liste' : 'Afficher en grille',
            onPressed: () => onGrid(!grid),
            icon: Icon(grid ? Icons.view_agenda_outlined : Icons.grid_view_rounded, color: AppColors.ink),
          ),
        ],
      ),
    );
  }
}

/// Filtres rapides : un toucher pour activer ou retirer.
class _FilterRow extends StatelessWidget {
  const _FilterRow({required this.query, required this.onReplace, required this.onCategory});

  final ProductQuery query;
  final ValueChanged<ProductQuery> onReplace;
  final ValueChanged<ProductQuery> onCategory;

  @override
  Widget build(BuildContext context) {
    final q = query;
    final facets = context.select((SearchAssistCubit c) => c.state.facets);
    final brand = q.brandId == null ? null : facets?.brand(q.brandId!);
    final model = brand?.models.where((m) => m.id == q.vehicleModelId).firstOrNull;
    final chips = <Widget>[
      if (brand != null)
        _QuickChip(
          label: [brandDisplayName(brand.name), ?model?.name, if (q.year != null) '${q.year}'].join(' '),
          icon: Icons.directions_car_outlined,
          selected: true,
          onTap: () => onReplace(q.copyWith(brandId: () => null, vehicleModelId: () => null, year: () => null)),
        ),
      if (q.universal == true)
        _QuickChip(
          label: 'Universelles',
          selected: true,
          onTap: () => onReplace(q.copyWith(universal: () => null)),
        ),
      _QuickChip(
        label: q.category ?? 'Catégorie',
        selected: q.category != null,
        dropdown: true,
        onTap: () => onCategory(q),
      ),
      _QuickChip(
        label: 'En stock',
        selected: q.inStock == true,
        onTap: () => onReplace(q.copyWith(inStock: () => q.inStock == true ? null : true)),
      ),
      for (final c in PartCondition.values)
        _QuickChip(
          label: c.label,
          selected: q.condition == c,
          onTap: () => onReplace(q.copyWith(condition: () => q.condition == c ? null : c)),
        ),
    ];
    return Container(
      color: AppColors.surface,
      height: 50,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
        itemCount: chips.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) => chips[i],
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.dropdown = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  /// Ouvre une liste (catégorie) : petite flèche vers le bas.
  final bool dropdown;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.brand : AppColors.background,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[Icon(icon, size: 16, color: fg), const SizedBox(width: 6)],
                Text(
                  label,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: fg),
                ),
                if (dropdown)
                  Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: fg)
                else if (selected && icon != null) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.close_rounded, size: 15, color: fg),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({required this.state, required this.scroll, required this.grid});

  final ProductSearchState state;
  final ScrollController scroll;
  final bool grid;

  @override
  Widget build(BuildContext context) {
    if (state.status.isLoading || state.status == LoadStatus.initial) {
      return const LoadingView();
    }
    if (state.status.isFailure) {
      return ErrorView(
        message: state.error ?? '',
        onRetry: () => context.read<ProductSearchBloc>().add(const SearchRefreshed()),
      );
    }
    if (state.items.isEmpty) {
      final q = state.query;
      final facets = context.select((SearchAssistCubit c) => c.state.facets);
      final brand = q.brandId == null ? null : facets?.brand(q.brandId!);
      final model = brand?.models.where((m) => m.id == q.vehicleModelId).firstOrNull;
      final vehicle = brand == null ? null : [brandDisplayName(brand.name), ?model?.name].join(' ');
      return ListView(
        padding: const EdgeInsets.fromLTRB(10, 32, 10, 32),
        children: [
          Icon(Icons.search_off_rounded, size: 44, color: AppColors.muted),
          const SizedBox(height: 12),
          const Text(
            'Aucune pièce trouvée en ligne',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              "Toutes nos pièces ne sont pas encore en ligne. Essayez la référence, un autre mot, ou retirez un filtre.",
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted),
            ),
          ),
          const SizedBox(height: 20),
          HelpCard(title: 'Nous la cherchons pour vous', part: q.search ?? q.category, vehicle: vehicle),
        ],
      );
    }
    final items = state.items;
    return RefreshIndicator(
      onRefresh: () async => context.read<ProductSearchBloc>().add(const SearchRefreshed()),
      child: CustomScrollView(
        controller: scroll,
        slivers: [
          if (grid)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              sliver: SliverGrid.builder(
                gridDelegate: productGridDelegate(context),
                itemCount: items.length,
                itemBuilder: (_, i) => ProductCard(product: items[i]),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
              sliver: DecoratedSliver(
                decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(20)),
                sliver: SliverList.builder(
                  itemCount: items.length,
                  itemBuilder: (_, i) => _ProductRow(product: items[i], divider: i < items.length - 1),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: state.loadingMore ? const LoadingView() : const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }
}

/// Résultat en liste : photo, désignation, marque et référence, disponibilité, prix.
class _ProductRow extends StatelessWidget {
  const _ProductRow({required this.product, required this.divider});

  final Product product;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final p = product;
    return InkWell(
      onTap: () => context.push(Routes.product(p.id), extra: p),
      child: Container(
        margin: const EdgeInsets.only(left: 14),
        padding: const EdgeInsets.fromLTRB(0, 12, 14, 12),
        decoration: BoxDecoration(
          border: divider ? Border(bottom: BorderSide(color: AppColors.border)) : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 76,
                height: 76,
                color: AppColors.background,
                child: AppNetworkImage(p.thumbnailUrl, placeholderIcon: Icons.settings_outlined),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.designation,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.25),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [p.manufacturer, p.reference].whereType<String>().join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                  const SizedBox(height: 6),
                  // Prix seul sur sa ligne : il reste lisible même avec une grande police.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      Fmt.price(p.priceTtc),
                      maxLines: 1,
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.ink),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: p.inStock ? AppColors.green : AppColors.orange,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              p.stockLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: p.inStock ? AppColors.green : AppColors.orangeDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (p.condition != PartCondition.newPart) BadgeChip(p.condition.label, color: AppColors.inkSoft),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
