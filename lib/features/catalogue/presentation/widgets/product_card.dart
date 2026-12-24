import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../../../shared/widgets/badge_chip.dart';
import '../../../watch/presentation/watch_buttons.dart';
import '../../domain/entities/product.dart';

class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final p = product;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        // La carte est passée à la fiche : prix et photo s'affichent sans attendre le réseau.
        onTap: () => context.push(Routes.product(p.id), extra: p),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AppNetworkImage(p.thumbnailUrl, placeholderIcon: Icons.settings_outlined),
                  if (p.condition != PartCondition.newPart)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: BadgeChip(p.condition.label, color: Colors.white, background: AppColors.brandSoft),
                    ),
                  if (p.proMaxDiscountPct != null && !p.viewerIsPro)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: BadgeChip(
                        'PRO −${p.proMaxDiscountPct!.round()} %',
                        color: Colors.white,
                        background: AppColors.pro,
                      ),
                    ),
                  Positioned(right: 6, bottom: 6, child: FavoriteButton(productId: p.id)),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.designation,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.25),
                    ),
                    const SizedBox(height: 2),
                    if (p.matchedReference case final m?)
                      // Recherche par n° de pièce : la référence du client, retrouvée sur cette pièce.
                      Row(
                        children: [
                          Icon(Icons.check_circle_rounded, size: 12, color: AppColors.green),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              m.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: AppColors.green, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      )
                    else
                      Text(
                        [p.manufacturer, p.reference].whereType<String>().join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: AppColors.muted),
                      ),
                    const Spacer(),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        Fmt.price(p.priceTtc),
                        maxLines: 1,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                    Text(
                      p.stockLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: p.inStock ? AppColors.green : AppColors.orangeDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hauteur d'une carte : photo + textes, qui suivent la taille de police du téléphone.
double productCardHeight(BuildContext context) => 168 + MediaQuery.textScalerOf(context).scale(100);

/// Grille de cartes produit (2 colonnes sur téléphone, plus sur tablette).
SliverGridDelegate productGridDelegate(BuildContext context) => SliverGridDelegateWithMaxCrossAxisExtent(
  maxCrossAxisExtent: 220,
  mainAxisExtent: productCardHeight(context),
  crossAxisSpacing: 10,
  mainAxisSpacing: 10,
);
