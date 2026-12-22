import 'package:material_ui/material_ui.dart';

import '../../../../../app/theme/app_colors.dart';
import '../../../../../shared/widgets/app_network_image.dart';
import '../../../domain/entities/catalogue_facets.dart';
import '../../widgets/category_tile.dart' show categoryIcon;

/// Catégories façon petites annonces : deux rangées qui défilent ensemble à l'horizontale,
/// tuiles de largeurs variées, nom en haut à gauche, photo inclinée en bas à droite.
/// La première tuile (« Tout ») est sombre.
class CategoryStrip extends StatelessWidget {
  const CategoryStrip({super.key, required this.categories, required this.onCategory, required this.onAll});

  final List<CategoryCard> categories;
  final ValueChanged<String> onCategory;
  final VoidCallback onAll;

  static const tileHeight = 84.0;
  static const gap = 8.0;

  /// Largeur selon la longueur du nom : les rangées gardent un rythme irrégulier.
  static double widthFor(String name) => (name.length * 8.6 + 64).clamp(116.0, 176.0);

  @override
  Widget build(BuildContext context) {
    // Répartition alternée : les deux rangées ont à peu près la même longueur.
    final top = <CategoryCard>[];
    final bottom = <CategoryCard>[];
    var topW = widthFor('Tout') - 20;
    var bottomW = 0.0;
    for (final c in categories) {
      if (topW <= bottomW) {
        top.add(c);
        topW += widthFor(c.name) + gap;
      } else {
        bottom.add(c);
        bottomW += widthFor(c.name) + gap;
      }
    }
    Widget row(List<Widget> tiles) => Row(
      children: [
        for (final t in tiles)
          Padding(
            padding: const EdgeInsets.only(right: gap),
            child: t,
          ),
      ],
    );

    return SizedBox(
      height: tileHeight * 2 + gap,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            row([_AllTile(onTap: onAll), for (final c in top) _CategoryTile(card: c, onTap: () => onCategory(c.name))]),
            const SizedBox(height: gap),
            row([for (final c in bottom) _CategoryTile(card: c, onTap: () => onCategory(c.name))]),
          ],
        ),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.card, required this.onTap});

  final CategoryCard card;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${card.name}, ${card.productCount} pièces',
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: CategoryStrip.widthFor(card.name),
            height: CategoryStrip.tileHeight,
            child: ExcludeSemantics(
              child: Stack(
                children: [
                  Positioned(
                    right: -12,
                    bottom: -12,
                    child: Transform.rotate(
                      angle: -0.14,
                      child: Container(
                        width: 72,
                        height: 58,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceAlt,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: const [BoxShadow(color: Color(0x1A17123A), blurRadius: 6, offset: Offset(0, 2))],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: card.imageUrl != null
                            ? AppNetworkImage(
                                card.imageUrl,
                                fit: BoxFit.cover,
                                placeholderIcon: categoryIcon(card.name),
                              )
                            : Icon(categoryIcon(card.name), color: AppColors.orange, size: 30),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                    child: Text(
                      card.name,
                      maxLines: 2,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.2),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AllTile extends StatelessWidget {
  const _AllTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Toutes les catégories',
      child: Material(
        color: AppColors.brand,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 96,
            height: CategoryStrip.tileHeight,
            child: ExcludeSemantics(
              child: Stack(
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(12, 10, 12, 0),
                    child: Text(
                      'Tout',
                      style: TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: SizedBox.square(
                      dimension: 36,
                      child: GridView.count(
                        crossAxisCount: 2,
                        mainAxisSpacing: 4,
                        crossAxisSpacing: 4,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: EdgeInsets.zero,
                        children: [
                          for (final c in const [
                            AppColors.orange,
                            Color(0xFFFDBA74),
                            Color(0xFFFDBA74),
                            AppColors.orange,
                          ])
                            DecoratedBox(
                              decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(4)),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
