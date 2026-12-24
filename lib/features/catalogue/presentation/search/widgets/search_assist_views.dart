import '../../../../../core/config/features.dart';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/router/routes.dart';
import '../../../../../app/theme/app_colors.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../shared/support/support_links.dart';
import '../../../../../shared/widgets/app_network_image.dart';
import '../../../../../shared/widgets/brand_mark.dart';
import '../../../../../shared/widgets/price_text.dart';
import '../../../../../shared/widgets/soft_card.dart';
import '../../../domain/entities/product_query.dart';
import '../../browse/widgets/browse_widgets.dart' show RowThumb;
import '../bloc/search_assist_cubit.dart';

/// Écran de départ (rien de tapé, aucun filtre) : mon véhicule, recherches récentes,
/// catégories et aide. Rien n'est chargé du catalogue : on aide à viser juste.
class SearchStartView extends StatelessWidget {
  const SearchStartView({super.key, required this.onSearch, required this.onQuery});

  /// Relance une recherche texte (recherche récente).
  final ValueChanged<String> onSearch;

  /// Ouvre les résultats pour ces critères (véhicule, catégorie).
  final ValueChanged<ProductQuery> onQuery;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SearchAssistCubit>().state;
    final cubit = context.read<SearchAssistCubit>();
    final vehicle = s.vehicle;
    final vehicleQuery = s.vehicleQuery;
    final cats = s.categories;
    final showVehicle = vehicleQuery != null || (vehicle == null && s.facets != null);
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 32),
      children: [
        if (showVehicle || Features.vinSearch) ...[
          SoftCard(
            child: Column(
              children: [
                if (showVehicle)
                  vehicleQuery != null
                      ? PlainRow(
                          leading: RowThumb(child: BrandMark(name: vehicle!.brandName, size: 28)),
                          title: '${brandDisplayName(vehicle.brandName)} ${vehicle.modelName}',
                          subtitle: vehicle.year == null
                              ? 'Mon véhicule · pièces compatibles'
                              : 'Mon véhicule · ${vehicle.year} · pièces compatibles',
                          onTap: () => onQuery(vehicleQuery),
                        )
                      : PlainRow(
                          leading: RowThumb(child: Icon(Icons.add_rounded, color: AppColors.orangeDark)),
                          title: 'Ajouter mon véhicule',
                          subtitle: 'Pour ne voir que les pièces qui lui vont',
                          onTap: () => context.push(Routes.garage),
                        ),
                if (Features.vinSearch) const VinRow(),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (s.recents.isNotEmpty) ...[
          SoftCard(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 6, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Récentes', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      ),
                      TextButton(onPressed: cubit.clearRecents, child: const Text('Effacer')),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [for (final r in s.recents) _RecentChip(text: r, onTap: () => onSearch(r))],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (cats.isNotEmpty) ...[
          SoftCard(
            title: 'Catégories',
            child: Column(
              children: [
                const SizedBox(height: 6),
                for (var i = 0; i < cats.length; i++)
                  PlainRow(
                    title: cats[i].name,
                    value: cats[i].productCount > 0 ? '${cats[i].productCount}' : null,
                    divider: i < cats.length - 1,
                    onTap: () => onQuery(ProductQuery(category: cats[i].name)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ] else if (s.facets == null)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
        HelpRow(vehicle: vehicle == null ? null : '${brandDisplayName(vehicle.brandName)} ${vehicle.modelName}'),
      ],
    );
  }
}

class _RecentChip extends StatelessWidget {
  const _RecentChip({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.history_rounded, size: 16, color: AppColors.muted),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Suggestions pendant la saisie : rechercher le texte, véhicule reconnu, catégories,
/// puis les 5 premières pièces (référence et prix) pour aller droit à la fiche.
class SearchSuggestionsView extends StatelessWidget {
  const SearchSuggestionsView({super.key, required this.onSearch, required this.onQuery});

  final ValueChanged<String> onSearch;
  final ValueChanged<ProductQuery> onQuery;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SearchAssistCubit>().state;
    final t = s.text;
    final v = s.matchedVehicle;
    final vehicleName = v == null ? null : [brandDisplayName(v.brand.name), ?v.model?.name].join(' ');
    final shortcuts = <Widget>[
      _SuggestionRow(
        icon: Icons.search_rounded,
        title: Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Rechercher '),
              _bold('« $t »'),
            ],
          ),
        ),
        onTap: () => onSearch(t),
      ),
      if (v != null)
        _SuggestionRow(
          icon: Icons.directions_car_outlined,
          title: Text.rich(
            TextSpan(
              children: [
                if (v.rest.isEmpty) const TextSpan(text: 'Toutes les pièces ') else _bold('« ${v.rest} » '),
                const TextSpan(text: 'pour '),
                _bold(vehicleName!),
              ],
            ),
          ),
          onTap: () => onQuery(
            ProductQuery(search: v.rest.isEmpty ? null : v.rest, brandId: v.brand.id, vehicleModelId: v.model?.id),
          ),
        ),
      for (final c in s.matchedCategories)
        _SuggestionRow(
          icon: Icons.category_outlined,
          title: Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Catégorie '),
                _bold(c),
              ],
            ),
          ),
          onTap: () => onQuery(ProductQuery(category: c)),
        ),
    ];
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 32),
      children: [
        SoftCard(
          child: Column(
            children: [
              for (var i = 0; i < shortcuts.length; i++) ...[
                shortcuts[i],
                if (i < shortcuts.length - 1) Divider(height: 1, indent: 52, color: AppColors.border),
              ],
            ],
          ),
        ),
        if (s.productsLoading && s.products.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: LinearProgressIndicator(minHeight: 2),
          ),
        if (s.products.isNotEmpty) ...[
          const SizedBox(height: 10),
          SoftCard(
            title: 'Pièces',
            child: Column(
              children: [
                const SizedBox(height: 6),
                for (var i = 0; i < s.products.length; i++)
                  PlainRow(
                    leading: RowThumb(
                      color: AppColors.surface,
                      child: AppNetworkImage(s.products[i].thumbnailUrl, placeholderIcon: Icons.settings_outlined),
                    ),
                    title: s.products[i].designation,
                    subtitle: [s.products[i].manufacturer, s.products[i].reference].whereType<String>().join(' · '),
                    trailing: s.products[i].priceTtc == null
                        ? null
                        : Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: PriceText(
                              Fmt.price(s.products[i].priceTtc),
                              maxShare: 0.3,
                              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                    divider: i < s.products.length - 1,
                    onTap: () => context.push(Routes.product(s.products[i].id), extra: s.products[i]),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        HelpRow(part: t),
      ],
    );
  }

  static TextSpan _bold(String text) => TextSpan(
    text: text,
    style: const TextStyle(fontWeight: FontWeight.w700),
  );
}

/// Pièce introuvable : une ligne qui ouvre WhatsApp avec la pièce et le véhicule pré-remplis.
class HelpRow extends StatelessWidget {
  const HelpRow({super.key, this.part, this.vehicle});

  final String? part;
  final String? vehicle;

  @override
  Widget build(BuildContext context) {
    final p = part?.trim();
    return SoftCard(
      child: PlainRow(
        leading: RowThumb(
          color: AppColors.greenSoft,
          child: Icon(Icons.support_agent_outlined, color: AppColors.green),
        ),
        title: p == null || p.isEmpty ? 'Pièce introuvable ?' : 'Demander « $p »',
        subtitle: 'Allô Kickas la cherche pour vous · WhatsApp',
        divider: false,
        onTap: () => openExternal(context, supportWhatsApp(partRequestMessage(part: p, vehicle: vehicle))),
      ),
    );
  }
}

/// Aucun résultat : on propose d'envoyer une photo ou un vocal, ou un message dans l'application.
class HelpCard extends StatelessWidget {
  const HelpCard({super.key, this.part, this.vehicle, this.title = 'Vous ne trouvez pas votre pièce ?'});

  final String? part;
  final String? vehicle;
  final String title;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
            'Envoyez une photo de la pièce ou de la carte grise, ou un vocal : Allô Kickas la trouve pour vous.',
            style: TextStyle(color: AppColors.muted, height: 1.35),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.green),
                  icon: const Icon(Icons.chat_outlined, size: 18),
                  label: const Text('WhatsApp'),
                  onPressed: () =>
                      openExternal(context, supportWhatsApp(partRequestMessage(part: part, vehicle: vehicle))),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.mail_outline, size: 18),
                  label: const Text('Message'),
                  onPressed: () => context.go(Routes.messages),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({required this.icon, required this.title, required this.onTap});

  final IconData icon;
  final Widget title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.muted),
          const SizedBox(width: 14),
          Expanded(
            child: DefaultTextStyle.merge(style: const TextStyle(fontSize: 15), child: title),
          ),
          Icon(Icons.north_west_rounded, size: 18, color: AppColors.muted),
        ],
      ),
    ),
  );
}

/// Entrée vers la recherche par VIN (recherche, catalogue, garage).
class VinRow extends StatelessWidget {
  const VinRow({super.key, this.divider = false});

  final bool divider;

  @override
  Widget build(BuildContext context) {
    return PlainRow(
      leading: RowThumb(
        color: AppColors.proSoft,
        child: Icon(Icons.pin_outlined, color: AppColors.pro),
      ),
      title: 'Recherche par VIN',
      subtitle: 'N° de châssis de la carte grise : pièces exactes',
      divider: divider,
      onTap: () => context.push(Routes.vin),
    );
  }
}
