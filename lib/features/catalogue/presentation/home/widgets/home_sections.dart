import 'package:material_ui/material_ui.dart';

import '../../../../../app/theme/app_colors.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../shared/widgets/brand_mark.dart';
import '../../../../account/domain/entities/profile.dart';
import '../../../../orders/domain/entities/order.dart';
import '../../../domain/entities/catalogue_facets.dart';
import '../../../domain/entities/product.dart';
import '../../widgets/product_card.dart';

class HomeSectionTitle extends StatelessWidget {
  const HomeSectionTitle(this.title, {super.key, this.subtitle, this.action, this.onAction});

  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 8, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.2),
                  ),
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle!, style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                  ),
              ],
            ),
          ),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ),
    );
  }
}

/// « Mon véhicule » : raccourci vers les pièces compatibles, ou invitation à l'ajouter.
class VehicleCard extends StatelessWidget {
  const VehicleCard({super.key, required this.vehicle, required this.onTap});

  final Vehicle? vehicle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final v = vehicle;
    final title = v == null ? 'Ajoutez votre véhicule' : [v.brandName, v.modelName].join(' ');
    final subtitle = v == null
        ? 'Pour ne voir que les pièces qui lui vont'
        : '${v.year != null ? '${v.year} · ' : ''}Voir les pièces compatibles';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: AppColors.orangeSoft, borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.all(8),
                  child: v != null && BrandMark.hasLogo(v.brandName)
                      ? BrandMark(name: v.brandName, size: 32)
                      : Icon(Icons.directions_car_filled_outlined, color: AppColors.orangeDark),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'MON VÉHICULE',
                        style: TextStyle(
                          fontSize: 10.5,
                          letterSpacing: 0.8,
                          color: AppColors.muted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      Text(subtitle, style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                    ],
                  ),
                ),
                Icon(v == null ? Icons.add_circle_outline : Icons.chevron_right, color: AppColors.orangeDark),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Commande en cours : statut et prochaine étape, en un coup d'œil.
class ActiveOrderCard extends StatelessWidget {
  const ActiveOrderCard({super.key, required this.order, required this.onTap});

  final Order order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final (icon, color, bg, hint) = switch (o.status) {
      OrderStatus.shipped => (
        Icons.local_shipping_outlined,
        AppColors.green,
        AppColors.greenSoft,
        'Livreur en route · suivre la commande',
      ),
      OrderStatus.ready => (
        Icons.storefront_outlined,
        AppColors.green,
        AppColors.greenSoft,
        o.pickupCode != null ? 'Code de retrait ${o.pickupCode}' : 'Prête au point de retrait',
      ),
      OrderStatus.pending when o.canPay => (
        Icons.account_balance_wallet_outlined,
        AppColors.orangeDark,
        AppColors.orangeSoft,
        'Paiement en attente · payer maintenant',
      ),
      _ => (
        Icons.inventory_2_outlined,
        AppColors.inkSoft,
        AppColors.proSoft,
        'Préparation en cours · ${Fmt.price(o.totalTtc)}',
      ),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon, color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${o.orderNumber} · ${o.statusLabel}', style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text(
                        hint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: AppColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Marques : logos ronds qui défilent à l'horizontale.
class BrandRail extends StatelessWidget {
  const BrandRail({super.key, required this.brands, required this.onBrand});

  final List<FacetBrand> brands;
  final ValueChanged<FacetBrand> onBrand;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 80,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        scrollDirection: Axis.horizontal,
        itemCount: brands.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, i) => BrandBubble(brand: brands[i], onTap: () => onBrand(brands[i])),
      ),
    );
  }
}

/// Logo seul dans une pastille ; le nom reste lu par les lecteurs d'écran.
class BrandBubble extends StatelessWidget {
  const BrandBubble({super.key, required this.brand, required this.onTap});

  final FacetBrand brand;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: brand.productCount > 0 ? brand.name : '${brand.name}, bientôt disponible',
      excludeSemantics: true,
      child: Material(
        color: AppColors.surface,
        shape: CircleBorder(side: BorderSide(color: AppColors.border)),
        elevation: 1.5,
        shadowColor: const Color(0x3317123A),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: 72,
            child: Padding(
              padding: const EdgeInsets.all(15),
              // Marque sans pièce pour l'instant : estompée, comme sur le site.
              child: Opacity(
                opacity: brand.productCount > 0 ? 1 : 0.45,
                child: BrandMark(name: brand.name, logoUrl: brand.logoUrl),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Engagements : livraison, paiement, garantie.
class TrustStrip extends StatelessWidget {
  const TrustStrip({super.key});

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.local_shipping_outlined, 'Livraison 24–48 h', 'Grand Abidjan'),
      (Icons.verified_user_outlined, 'Paiement sécurisé', 'Mobile Money, espèces'),
      (Icons.workspace_premium_outlined, 'Pièces garanties', 'Retour si incompatible'),
    ];
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          for (final (icon, title, text) in items)
            Expanded(
              child: Column(
                children: [
                  Icon(icon, color: AppColors.orangeDark),
                  const SizedBox(height: 6),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    text,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10.5, color: AppColors.muted),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Pièces en rangée horizontale (même carte que la grille).
class ProductRail extends StatelessWidget {
  const ProductRail({super.key, required this.products});

  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: productCardHeight(context),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: products.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) => SizedBox(width: 168, child: ProductCard(product: products[i])),
      ),
    );
  }
}
