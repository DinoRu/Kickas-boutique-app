import 'package:material_ui/material_ui.dart';

import '../../../../../app/theme/app_colors.dart';
import '../../../../../shared/widgets/app_network_image.dart';
import '../../../../../shared/widgets/brand_mark.dart';
import '../../../domain/entities/catalogue_facets.dart';

/// « 140 pièces », « 1 pièce ».
String partsCount(int n) => '$n pièce${n > 1 ? 's' : ''}';

/// En-tête blanc aux coins arrondis du catalogue : retour, titre, sous-titre et contenu (recherche…).
class CatalogueHeader extends StatelessWidget {
  const CatalogueHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.back = false,
    this.child,
  });

  final String title;
  final String? subtitle;

  /// Logo de la marque, photo du modèle.
  final Widget? leading;
  final Widget? trailing;
  final bool back;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(back ? 4 : 16, MediaQuery.paddingOf(context).top + 8, 12, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (back) const BackButton(color: AppColors.orange),
              if (leading != null) ...[leading!, const SizedBox(width: 12)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: back ? 21 : 26,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13.5, color: AppColors.muted),
                      ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          if (child != null) ...[
            const SizedBox(height: 12),
            Padding(
              padding: EdgeInsets.only(left: back ? 12 : 0),
              child: child,
            ),
          ],
        ],
      ),
    );
  }
}

/// Champ de recherche gris, sans bordure (ouvre la recherche ou filtre la liste).
class CatalogueSearchField extends StatelessWidget {
  const CatalogueSearchField({super.key, required this.hint, this.onTap, this.onChanged, this.onSubmitted});

  final String hint;

  /// Champ « bouton » : ouvre l'écran de recherche.
  final VoidCallback? onTap;
  final ValueChanged<String>? onChanged;

  /// Touche « Rechercher » du clavier.
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextField(
      readOnly: onTap != null,
      onTap: onTap,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hint,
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
      ),
    );
  }
}

/// Fil d'Ariane : « Catalogue › Toyota › Corolla » ; les étapes précédentes se touchent.
class CatalogueTrail extends StatelessWidget {
  const CatalogueTrail({super.key, required this.steps});

  /// Libellé et action (null pour l'étape courante).
  final List<(String, VoidCallback?)> steps;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0) Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.faint),
            InkWell(
              onTap: steps[i].$2,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                child: Text(
                  steps[i].$1,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: steps[i].$2 == null ? FontWeight.w700 : FontWeight.w500,
                    color: steps[i].$2 == null ? AppColors.ink : AppColors.orangeDark,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Carré gris arrondi qui encadre un logo, une icône ou une photo en tête de ligne.
class RowThumb extends StatelessWidget {
  const RowThumb({super.key, required this.child, this.width = 44, this.height = 44, this.color});

  final Widget child;
  final double width;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: width,
        height: height,
        color: color ?? AppColors.background,
        alignment: Alignment.center,
        child: child,
      ),
    );
  }
}

/// Tuile de modèle : photo du véhicule sur fond clair, nom et nombre de pièces compatibles.
/// Sans [model], c'est la tuile « Toutes les pièces » de la marque ([title], [count]).
class ModelTile extends StatelessWidget {
  const ModelTile({super.key, this.model, required this.onTap, this.title, this.count});

  final FacetModel? model;
  final VoidCallback onTap;
  final String? title;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final m = model;
    final n = m?.productCount ?? count ?? 0;
    final available = n > 0;
    final name = m?.name ?? title ?? '';
    final sub = available ? partsCount(n) : 'Bientôt disponible';
    return Semantics(
      button: true,
      label: '$name, $sub',
      excludeSemantics: true,
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: ColoredBox(
                      color: m == null ? AppColors.orangeSoft : AppColors.background,
                      child: m == null
                          ? Center(child: Icon(Icons.grid_view_rounded, size: 34, color: AppColors.orangeDark))
                          : Opacity(
                              opacity: available ? 1 : 0.45,
                              child: AppNetworkImage(m.thumbnailUrl, placeholderIcon: Icons.directions_car_outlined),
                            ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 9, 10, 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: available || m == null ? AppColors.ink : AppColors.muted,
                      ),
                    ),
                    Text(
                      sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: available ? AppColors.muted : AppColors.faint),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Marque : logo seul sur une carte blanche ; le nom est lu par les lecteurs d'écran.
class BrandLogoTile extends StatelessWidget {
  const BrandLogoTile({super.key, required this.brand, required this.onTap});

  final FacetBrand brand;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: brand.productCount > 0
          ? brandDisplayName(brand.name)
          : '${brandDisplayName(brand.name)}, bientôt disponible',
      excludeSemantics: true,
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            // Marque sans pièce pour l'instant : estompée, comme sur le site.
            child: Opacity(
              opacity: brand.productCount > 0 ? 1 : 0.45,
              child: Center(
                child: BrandMark(name: brand.name, logoUrl: brand.logoUrl, size: 60),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
