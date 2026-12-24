import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/theme/app_colors.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../shared/widgets/badge_chip.dart';
import '../../../../../shared/widgets/quantity_stepper.dart';
import '../../../../watch/presentation/watch_buttons.dart';
import '../../../domain/entities/compatibility.dart';
import '../../../domain/entities/product.dart';
import '../../../domain/entities/product_detail.dart';
import '../../../domain/entities/product_reviews.dart';

/// Bloc blanc d'une section de la fiche.
class DetailSection extends StatelessWidget {
  const DetailSection({super.key, this.title, this.trailing, required this.child, this.padding, this.titleInset = 0});

  final String? title;

  /// Marge du titre quand le contenu va jusqu'aux bords (liste horizontale).
  final double titleInset;
  final Widget? trailing;
  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface,
      margin: const EdgeInsets.only(bottom: 8),
      padding: padding ?? const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null)
            Padding(
              padding: EdgeInsets.fromLTRB(titleInset, 0, titleInset, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(title!, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
          child,
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Prix et achat

class PriceSection extends StatelessWidget {
  const PriceSection({
    super.key,
    required this.product,
    required this.quantity,
    required this.maxQuantity,
    required this.unitPriceTtc,
    required this.onQuantity,
    this.reviews,
    this.onReviewsTap,
  });

  final Product product;
  final int quantity;
  final int maxQuantity;
  final num? unitPriceTtc;
  final ValueChanged<int> onQuantity;
  final ProductReviews? reviews;
  final VoidCallback? onReviewsTap;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final tierApplied = unitPriceTtc != null && p.priceTtc != null && unitPriceTtc! < p.priceTtc!;
    return DetailSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            runSpacing: 4,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  Fmt.price(unitPriceTtc ?? p.priceTtc),
                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.5, height: 1),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(left: 6, bottom: 2),
                child: Text('/ pièce', style: TextStyle(fontSize: 15, color: AppColors.muted)),
              ),
              if (tierApplied)
                Padding(
                  padding: const EdgeInsets.only(left: 8, bottom: 2),
                  child: Text(
                    Fmt.price(p.priceTtc),
                    style: TextStyle(fontSize: 15, color: AppColors.muted, decoration: TextDecoration.lineThrough),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(p.designation, style: TextStyle(fontSize: 17, height: 1.35, color: AppColors.ink)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              BadgeChip(
                p.condition.label + (p.conditionGrade != null ? ' · grade ${p.conditionGrade}' : ''),
                color: p.condition == PartCondition.newPart ? AppColors.green : AppColors.orangeDark,
              ),
              if (p.warrantyDays != null) BadgeChip('Garantie ${warrantyLabel(p.warrantyDays!)}', color: AppColors.pro),
              Text('Réf. ${p.reference}', style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
            ],
          ),
          if (reviews != null && !reviews!.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: InkWell(
                onTap: onReviewsTap,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Stars(rating: reviews!.average ?? 0, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        '${_avg(reviews!.average)} · ${reviews!.count} avis',
                        style: const TextStyle(fontWeight: FontWeight.w700, decoration: TextDecoration.underline),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Text('Quantité', style: TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              QuantityStepper(value: quantity, max: maxQuantity, enabled: p.orderable, onChanged: onQuantity),
            ],
          ),
          if (p.orderable && quantity > p.stockQuantity.clamp(0, 1 << 30))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                p.stockQuantity > 0
                    ? '${p.stockQuantity} en stock, ${quantity - p.stockQuantity} en pré-commande'
                    : 'En pré-commande : commandée chez le fournisseur pour vous',
                textAlign: TextAlign.end,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.orangeDark),
              ),
            ),
          if (p.priceTiers.isNotEmpty) _ProTiers(tiers: p.priceTiers, quantity: quantity),
          if (!p.viewerIsPro && p.proMaxDiscountPct != null)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppColors.proSoft, borderRadius: BorderRadius.circular(10)),
              child: Row(
                children: [
                  BadgeChip('PRO', color: Colors.white, background: AppColors.pro),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      "Garages et flottes : jusqu'à −${p.proMaxDiscountPct!.round()} % par quantité.",
                      style: TextStyle(color: AppColors.proInk, fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// « 1 an », « 6 mois », « 45 j ».
String warrantyLabel(int days) => days % 365 == 0
    ? '${days ~/ 365} an${days >= 730 ? 's' : ''}'
    : days % 30 == 0
    ? '${days ~/ 30} mois'
    : '$days j';

String _avg(double? v) => v == null ? '—' : v.toStringAsFixed(1).replaceAll('.', ',');

class _ProTiers extends StatelessWidget {
  const _ProTiers({required this.tiers, required this.quantity});

  final List<PriceTier> tiers;
  final int quantity;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.proSoft, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Vos prix pro par quantité',
            style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.pro),
          ),
          const SizedBox(height: 6),
          for (final t in tiers)
            Builder(
              builder: (context) {
                final active = quantity >= t.minQty && (t.maxQty == null || quantity <= t.maxQty!);
                final style = TextStyle(
                  fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                  color: active ? AppColors.pro : AppColors.ink,
                );
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(t.maxQty == null ? 'Dès ${t.minQty}' : '${t.minQty} à ${t.maxQty}', style: style),
                      ),
                      Text(Fmt.price(t.priceTtc), style: style),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Compatibilité

class CompatibilityBanner extends StatelessWidget {
  const CompatibilityBanner({super.key, required this.compatibility, this.onSeeVehicles});

  final Compatibility compatibility;
  final VoidCallback? onSeeVehicles;

  @override
  Widget build(BuildContext context) {
    final (icon, color, bg, title, text) = switch (compatibility.status) {
      CompatibilityStatus.compatible => (
        Icons.verified,
        AppColors.green,
        AppColors.greenSoft,
        'Compatible avec votre véhicule',
        compatibility.vehicleLabel,
      ),
      CompatibilityStatus.universal => (
        Icons.verified,
        AppColors.green,
        AppColors.greenSoft,
        'Pièce universelle',
        'Convient à votre ${compatibility.vehicleLabel}',
      ),
      CompatibilityStatus.checkYear => (
        Icons.help_outline,
        AppColors.orangeDark,
        AppColors.orangeSoft,
        'Vérifiez l\'année',
        '${compatibility.vehicleLabel} : année hors des années référencées',
      ),
      CompatibilityStatus.notListed => (
        Icons.info_outline,
        AppColors.orangeDark,
        AppColors.orangeSoft,
        'Non référencée pour votre véhicule',
        '${compatibility.vehicleLabel} · demandez-nous avant de commander',
      ),
    };
    return Container(
      color: AppColors.surface,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onSeeVehicles,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(fontWeight: FontWeight.w800, color: color),
                      ),
                      Text(text, style: const TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
                if (onSeeVehicles != null) Icon(Icons.chevron_right, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Livraison

class DeliverySection extends StatelessWidget {
  const DeliverySection({super.key, required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final days = p.deliveryDays;
    final eta = days == null ? null : DateTime.now().add(Duration(days: days == 0 ? 1 : days));
    final etaText = eta == null ? null : DateFormat('EEEE d MMMM', 'fr_FR').format(eta);
    return DetailSection(
      title: 'Livraison et retrait',
      child: Column(
        children: [
          _InfoRow(
            icon: p.inStock ? Icons.inventory_2_outlined : Icons.schedule,
            color: p.inStock ? AppColors.green : AppColors.orangeDark,
            title: p.inStock ? 'En stock' : 'Rupture de stock · pré-commande',
            text: p.inStock
                ? (p.stockQuantity <= 5
                      ? 'Plus que ${p.stockQuantity} disponible${p.stockQuantity > 1 ? 's' : ''}'
                      : 'Expédiée sous 24 h')
                : 'Commandée chez le fournisseur pour vous',
          ),
          _InfoRow(
            icon: Icons.local_shipping_outlined,
            title: 'Livraison à domicile',
            text: etaText != null ? 'Estimée ${_cap(etaText)} à Abidjan' : 'Délai confirmé à la commande',
          ),
          const _InfoRow(
            icon: Icons.storefront_outlined,
            title: 'Retrait en point relais',
            text: 'Code de retrait envoyé dès que la commande est prête',
          ),
          const _InfoRow(
            icon: Icons.account_balance_wallet_outlined,
            title: 'Paiement',
            text: 'Wave, Orange Money · espèces au retrait ou à la livraison',
          ),
          if (p.warrantyDays != null)
            _InfoRow(
              icon: Icons.shield_outlined,
              title: 'Garantie ${p.warrantyDays} jours',
              text: 'Retour possible si la pièce ne convient pas',
              last: true,
            ),
        ],
      ),
    );
  }

  static String _cap(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.title, required this.text, this.color, this.last = false});

  final IconData icon;
  final String title;
  final String text;
  final Color? color;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 14),
      child: Row(
        children: [
          DetailIcon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w700, color: color),
                ),
                Text(text, style: TextStyle(fontSize: 13, color: AppColors.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Description

class ExpandableText extends StatefulWidget {
  const ExpandableText(this.text, {super.key, this.maxLines = 4});

  final String text;
  final int maxLines;

  @override
  State<ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<ExpandableText> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(height: 1.5, fontSize: 14.5);
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: widget.maxLines,
          textDirection: Directionality.of(context),
        )..layout(maxWidth: constraints.maxWidth);
        final overflows = painter.didExceedMaxLines;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.topCenter,
              child: Text(
                widget.text,
                style: style,
                maxLines: _open ? null : widget.maxLines,
                overflow: _open ? null : TextOverflow.ellipsis,
              ),
            ),
            if (overflows)
              TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero, foregroundColor: AppColors.orangeDark),
                onPressed: () => setState(() => _open = !_open),
                child: Text(_open ? 'Réduire' : 'Lire la suite'),
              ),
          ],
        );
      },
    );
  }
}

/// Lignes « libellé : valeur » sur deux colonnes, sans fond (référence, marque, caractéristiques…).
class SpecsTable extends StatelessWidget {
  const SpecsTable({super.key, required this.specs, this.spacing = 7});

  final List<ProductSpec> specs;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final s in specs)
          Padding(
            padding: EdgeInsets.symmetric(vertical: spacing),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 9,
                  child: Text(s.label, style: TextStyle(fontSize: 15, color: AppColors.muted)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 11,
                  child: Text(
                    s.value,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.ink),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// « Détails rapides » : les premières lignes ; la flèche ouvre la liste complète.
class QuickDetails extends StatelessWidget {
  const QuickDetails({super.key, required this.rows, this.visible = 6});

  final List<ProductSpec> rows;
  final int visible;

  void _open(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheet) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.85),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 60,
                width: double.infinity,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Semantics(
                      header: true,
                      child: const Text('Détails rapides', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    ),
                    Positioned(
                      right: 6,
                      child: IconButton(
                        tooltip: 'Fermer',
                        onPressed: () => Navigator.of(sheet).pop(),
                        icon: Icon(Icons.close_rounded, color: AppColors.ink),
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                  child: SpecsTable(specs: rows, spacing: 9),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final more = rows.length > visible;
    return DetailSection(
      padding: const EdgeInsets.fromLTRB(16, 6, 6, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _open(context),
            child: SizedBox(
              height: 44,
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: const Text('Détails rapides', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                    ),
                  ),
                  if (more) Text('Tout voir (${rows.length})', style: TextStyle(fontSize: 14, color: AppColors.muted)),
                  const SizedBox(width: 2),
                  Icon(Icons.chevron_right_rounded, color: AppColors.ink),
                  const SizedBox(width: 6),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: SpecsTable(specs: more ? rows.take(visible).toList() : rows),
          ),
        ],
      ),
    );
  }
}

/// Icône dans une tuile grise arrondie, la même pour toutes les lignes de la fiche
/// (livraison, véhicules, aide) ; centrée verticalement sur le texte qui la suit.
class DetailIcon extends StatelessWidget {
  const DetailIcon(this.icon, {super.key, this.color, this.background});

  final IconData icon;
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: background ?? AppColors.background, borderRadius: BorderRadius.circular(12)),
      child: Icon(icon, size: 21, color: color ?? AppColors.inkSoft),
    );
  }
}

class FitmentList extends StatelessWidget {
  const FitmentList({super.key, required this.fitments, this.limit});

  final List<ProductFitment> fitments;
  final int? limit;

  @override
  Widget build(BuildContext context) {
    final shown = limit == null ? fitments : fitments.take(limit!).toList();
    return Column(
      children: [
        for (final f in shown)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                const DetailIcon(Icons.directions_car_outlined),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${f.brandName ?? ''} ${f.modelName}'.trim(),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        [f.years, if (f.engine != null) 'moteur ${f.engine}'].join(' · '),
                        style: TextStyle(fontSize: 13, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Avis

class Stars extends StatelessWidget {
  const Stars({super.key, required this.rating, this.size = 14});

  final double rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${_avg(rating)} sur 5',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 1; i <= 5; i++)
              Icon(
                rating >= i
                    ? Icons.star_rounded
                    : rating >= i - 0.5
                    ? Icons.star_half_rounded
                    : Icons.star_outline_rounded,
                size: size,
                color: const Color(0xFFF59E0B),
              ),
          ],
        ),
      ),
    );
  }
}

class ReviewsSummary extends StatelessWidget {
  const ReviewsSummary({super.key, required this.reviews});

  final ProductReviews reviews;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Column(
          children: [
            Text(_avg(reviews.average), style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800, height: 1)),
            const SizedBox(height: 4),
            Stars(rating: reviews.average ?? 0),
            const SizedBox(height: 2),
            Text('${reviews.count} avis', style: TextStyle(fontSize: 12, color: AppColors.muted)),
          ],
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(
            children: [
              for (var s = 5; s >= 1; s--)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 1.5),
                  child: Row(
                    children: [
                      SizedBox(width: 12, child: Text('$s', style: const TextStyle(fontSize: 12))),
                      const SizedBox(width: 6),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: reviews.share(s),
                            minHeight: 6,
                            backgroundColor: AppColors.border,
                            color: const Color(0xFFF59E0B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class ReviewTile extends StatelessWidget {
  const ReviewTile({super.key, required this.review});

  final ProductReview review;

  @override
  Widget build(BuildContext context) {
    final r = review;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Stars(rating: r.rating.toDouble()),
              const SizedBox(width: 8),
              if (r.verified) BadgeChip('Achat vérifié', color: AppColors.green),
              const Spacer(),
              Text(Fmt.date(r.createdAt), style: TextStyle(fontSize: 12, color: AppColors.muted)),
            ],
          ),
          if (r.title != null) ...[
            const SizedBox(height: 6),
            Text(r.title!, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
          if (r.comment != null) ...[const SizedBox(height: 4), Text(r.comment!, style: const TextStyle(height: 1.4))],
          const SizedBox(height: 4),
          Text(
            [r.author, r.vehicle].whereType<String>().join(' · '),
            style: TextStyle(fontSize: 12, color: AppColors.muted),
          ),
          if (r.adminReply != null)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(10)),
              child: Text('Réponse du vendeur : ${r.adminReply}', style: const TextStyle(fontSize: 13)),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Similaires

/// Titre de la grille « Dans la même catégorie » (la grille elle-même est un
/// SliverGrid de la page : elle défile verticalement avec la fiche).
class SimilarHeader extends StatelessWidget {
  const SimilarHeader({super.key, required this.onSeeAll});

  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: const Text('Recommandé pour vous', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ),
          ),
          TextButton(onPressed: onSeeAll, child: const Text('Tout voir')),
        ],
      ),
    );
  }
}

/// Pièce en rupture : on peut la pré-commander, ou demander à l'équipe une solution rapide.
class PreorderNotice extends StatelessWidget {
  const PreorderNotice({super.key, required this.product, required this.onUrgent});

  final Product product;
  final VoidCallback onUrgent;

  @override
  Widget build(BuildContext context) {
    final days = product.deliveryDays;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.orangeSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.orangeBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.schedule_rounded, size: 20, color: AppColors.orangeDark),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'En rupture : disponible en pré-commande',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            days != null && days > 0
                ? 'Kickas la commande chez le fournisseur pour vous : livraison sous $days jour${days > 1 ? 's' : ''} '
                      'environ. Vous commandez et payez comme d\'habitude.'
                : 'Kickas la commande chez le fournisseur pour vous : l\'équipe vous confirme le délai. '
                      'Vous commandez et payez comme d\'habitude.',
            style: const TextStyle(fontSize: 13, height: 1.35),
          ),
          const SizedBox(height: 10),
          StockAlertButton(productId: product.id),
          const SizedBox(height: 4),
          TextButton.icon(
            onPressed: onUrgent,
            icon: const Icon(Icons.bolt_rounded, size: 18),
            label: const Text('Besoin urgent ? Discuter avec l\'équipe'),
          ),
        ],
      ),
    );
  }
}
