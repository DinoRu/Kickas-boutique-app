import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../../app/theme/app_colors.dart';
import '../../../../../core/di/injection.dart';
import '../../../../../shared/widgets/brand_mark.dart';
import '../../../domain/entities/catalogue_facets.dart';
import '../../../domain/entities/product.dart';
import '../../../domain/entities/product_query.dart';
import '../../../domain/repositories/catalogue_repository.dart';

/// Panneau de filtres (véhicule, catégorie, état, disponibilité) avec le nombre de pièces
/// correspondantes mis à jour à chaque choix. Renvoie les critères choisis, ou `null` si fermé.
Future<ProductQuery?> showProductFilters(BuildContext context, {ProductQuery initial = const ProductQuery()}) {
  return showModalBottomSheet<ProductQuery>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => ProductFiltersSheet(initial: initial),
  );
}

class ProductFiltersSheet extends StatefulWidget {
  const ProductFiltersSheet({super.key, required this.initial});

  final ProductQuery initial;

  @override
  State<ProductFiltersSheet> createState() => _ProductFiltersSheetState();
}

class _ProductFiltersSheetState extends State<ProductFiltersSheet> {
  final _repo = sl<CatalogueRepository>();
  late ProductQuery _q = widget.initial;
  CatalogueFacets? _facets;
  int? _count;
  bool _counting = false;
  Timer? _debounce;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _repo.facets().then((f) => mounted ? setState(() => _facets = f) : null, onError: (_) {});
    _recount();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _set(ProductQuery q) {
    setState(() => _q = q);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _recount);
  }

  /// Nombre de pièces pour les critères en cours ; seule la dernière réponse compte.
  Future<void> _recount() async {
    final id = ++_request;
    setState(() => _counting = true);
    try {
      final page = await _repo.products(_q, limit: 1);
      if (mounted && id == _request) setState(() => _count = page.total);
    } catch (_) {
      if (mounted && id == _request) setState(() => _count = null);
    } finally {
      if (mounted && id == _request) setState(() => _counting = false);
    }
  }

  // Les filtres seuls : on garde le texte recherché.
  ProductQuery get _cleared => ProductQuery(search: _q.search);

  /// Renvoie l'option choisie, [_anyOption] pour « toutes les … », ou `null` si fermé.
  Future<Object?> _pick<T extends Object>({
    required String title,
    required List<T> options,
    required String Function(T) label,
    String? Function(T)? subtitle,
    Widget Function(T)? leading,
    required bool Function(T) selected,
    required String anyLabel,
  }) {
    return showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _OptionList<T>(
        title: title,
        options: options,
        label: label,
        subtitle: subtitle,
        leading: leading,
        selected: selected,
        anyLabel: anyLabel,
      ),
    );
  }

  Future<void> _pickBrand(CatalogueFacets f) async {
    final picked = await _pick<FacetBrand>(
      title: 'Marque du véhicule',
      options: f.brands,
      label: (b) => brandDisplayName(b.name),
      subtitle: (b) => b.productCount == 0 ? 'Bientôt disponible' : null,
      leading: (b) => SizedBox(
        width: 36,
        height: 28,
        child: BrandMark(name: b.name, logoUrl: b.logoUrl, size: 28),
      ),
      selected: (b) => b.id == _q.brandId,
      anyLabel: 'Toutes les marques',
    );
    if (picked == _anyOption) {
      _set(_q.copyWith(brandId: () => null, vehicleModelId: () => null, year: () => null));
    } else if (picked is FacetBrand && picked.id != _q.brandId) {
      _set(_q.copyWith(brandId: () => picked.id, vehicleModelId: () => null, year: () => null, universal: () => null));
    }
  }

  Future<void> _pickModel(FacetBrand brand) async {
    final models = [...brand.models]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final picked = await _pick<FacetModel>(
      title: 'Modèle ${brandDisplayName(brand.name)}',
      options: models,
      label: (m) => m.name,
      subtitle: (m) => m.productCount == 0 ? 'Bientôt disponible' : '${m.productCount} pièces',
      selected: (m) => m.id == _q.vehicleModelId,
      anyLabel: 'Tous les modèles',
    );
    if (picked == _anyOption) {
      _set(_q.copyWith(vehicleModelId: () => null, year: () => null));
    } else if (picked is FacetModel) {
      _set(_q.copyWith(vehicleModelId: () => picked.id));
    }
  }

  Future<void> _pickYear() async {
    final now = DateTime.now().year;
    final picked = await _pick<int>(
      title: 'Année du véhicule',
      options: [for (var y = now + 1; y >= 1990; y--) y],
      label: (y) => '$y',
      selected: (y) => y == _q.year,
      anyLabel: 'Toutes les années',
    );
    if (picked == _anyOption) {
      _set(_q.copyWith(year: () => null));
    } else if (picked is int) {
      _set(_q.copyWith(year: () => picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = _facets;
    final brand = _q.brandId == null ? null : f?.brand(_q.brandId!);
    final model = brand?.models.where((m) => m.id == _q.vehicleModelId).firstOrNull;
    final categories = f == null
        ? const <String>[]
        : f.categoryCards.isNotEmpty
        ? f.categoryCards.map((c) => c.name).toList()
        : f.categories;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 1,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 4),
            child: Row(
              children: [
                const Expanded(
                  child: Text('Filtres', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                ),
                if (!_cleared.isEmpty || _q != _cleared)
                  TextButton(onPressed: () => _set(_cleared), child: const Text('Tout effacer')),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              children: [
                const _Title('Mon véhicule'),
                _SelectTile(
                  icon: Icons.directions_car_outlined,
                  label: 'Marque',
                  value: brand == null ? null : brandDisplayName(brand.name),
                  placeholder: 'Toutes les marques',
                  enabled: f != null && _q.universal != true,
                  onTap: () => _pickBrand(f!),
                  onClear: brand == null
                      ? null
                      : () => _set(_q.copyWith(brandId: () => null, vehicleModelId: () => null, year: () => null)),
                ),
                const SizedBox(height: 10),
                _SelectTile(
                  icon: Icons.category_outlined,
                  label: 'Modèle',
                  value: model?.name,
                  placeholder: brand == null ? "Choisissez d'abord la marque" : 'Tous les modèles',
                  enabled: brand != null,
                  onTap: () => _pickModel(brand!),
                  onClear: model == null ? null : () => _set(_q.copyWith(vehicleModelId: () => null, year: () => null)),
                ),
                if (model != null) ...[
                  const SizedBox(height: 10),
                  _SelectTile(
                    icon: Icons.event_outlined,
                    label: 'Année',
                    value: _q.year?.toString(),
                    placeholder: 'Toutes les années',
                    enabled: true,
                    onTap: _pickYear,
                    onClear: _q.year == null ? null : () => _set(_q.copyWith(year: () => null)),
                  ),
                ],
                const SizedBox(height: 4),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Pièces universelles uniquement'),
                  subtitle: const Text('Huiles, ampoules, accessoires… pour tous les véhicules'),
                  value: _q.universal == true,
                  onChanged: (v) => _set(
                    v
                        ? _q.copyWith(
                            universal: () => true,
                            brandId: () => null,
                            vehicleModelId: () => null,
                            year: () => null,
                          )
                        : _q.copyWith(universal: () => null),
                  ),
                ),
                const _Title('Catégorie'),
                if (f == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in categories)
                        ChoiceChip(
                          label: Text(c),
                          selected: _q.category == c,
                          onSelected: (v) => _set(_q.copyWith(category: () => v ? c : null)),
                        ),
                    ],
                  ),
                const _Title('État'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Tous'),
                      selected: _q.condition == null,
                      onSelected: (_) => _set(_q.copyWith(condition: () => null)),
                    ),
                    for (final c in PartCondition.values)
                      ChoiceChip(
                        label: Text(c.label),
                        selected: _q.condition == c,
                        onSelected: (v) => _set(_q.copyWith(condition: () => v ? c : null)),
                      ),
                  ],
                ),
                const _Title('Disponibilité'),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('En stock uniquement'),
                  subtitle: const Text('Disponible tout de suite'),
                  value: _q.inStock == true,
                  onChanged: (v) => _set(_q.copyWith(inStock: () => v ? true : null)),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.orange),
                  onPressed: _count == 0 ? null : () => Navigator.pop(context, _q),
                  child: _counting && _count == null
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                        )
                      : Text(
                          _count == null
                              ? 'Voir les pièces'
                              : _count == 0
                              ? 'Aucune pièce : élargissez les filtres'
                              : 'Voir ${_count!} pièce${_count! > 1 ? 's' : ''}',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Valeur renvoyée par une liste de choix pour « toutes les … » (distincte de « fermé sans choisir »).
const Object _anyOption = _Any();

class _Any {
  const _Any();
}

class _OptionList<T extends Object> extends StatefulWidget {
  const _OptionList({
    required this.title,
    required this.options,
    required this.label,
    required this.selected,
    required this.anyLabel,
    this.subtitle,
    this.leading,
  });

  final String title;
  final List<T> options;
  final String Function(T) label;
  final String? Function(T)? subtitle;
  final Widget Function(T)? leading;
  final bool Function(T) selected;
  final String anyLabel;

  @override
  State<_OptionList<T>> createState() => _OptionListState<T>();
}

class _OptionListState<T extends Object> extends State<_OptionList<T>> {
  String _filter = '';

  @override
  Widget build(BuildContext context) {
    final f = _filter.trim().toLowerCase();
    final shown = f.isEmpty
        ? widget.options
        : widget.options.where((o) => widget.label(o).toLowerCase().contains(f)).toList();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 1,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ),
          if (widget.options.length > 10)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Rechercher',
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _filter = v),
              ),
            ),
          Expanded(
            child: ListView(
              controller: scroll,
              children: [
                if (f.isEmpty)
                  ListTile(
                    title: Text(widget.anyLabel, style: const TextStyle(fontWeight: FontWeight.w600)),
                    onTap: () => Navigator.pop(context, _anyOption),
                  ),
                for (final o in shown)
                  ListTile(
                    leading: widget.leading?.call(o),
                    title: Text(widget.label(o)),
                    subtitle: widget.subtitle?.call(o) == null ? null : Text(widget.subtitle!(o)!),
                    trailing: widget.selected(o) ? Icon(Icons.check, color: AppColors.green) : null,
                    onTap: () => Navigator.pop(context, o),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 10),
    child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
  );
}

class _SelectTile extends StatelessWidget {
  const _SelectTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.placeholder,
    required this.enabled,
    required this.onTap,
    this.onClear,
  });

  final IconData icon;
  final String label;
  final String? value;
  final String placeholder;
  final bool enabled;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: value != null ? AppColors.orange : AppColors.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
            child: Row(
              children: [
                Icon(icon, color: AppColors.muted),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: TextStyle(fontSize: 12, color: AppColors.muted)),
                      Text(
                        value ?? placeholder,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: value != null ? FontWeight.w700 : FontWeight.w400,
                          color: value != null ? null : AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onClear != null)
                  IconButton(tooltip: 'Retirer', icon: const Icon(Icons.close), onPressed: onClear)
                else
                  const Padding(padding: EdgeInsets.all(12), child: Icon(Icons.expand_more)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
