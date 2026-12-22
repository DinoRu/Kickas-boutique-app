import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../domain/entities/order.dart';

/// Articles d'une commande en grille (photo, quantité, désignation, prix) ;
/// un article encore au catalogue ouvre sa fiche (pour le racheter).
class OrderItemsGrid extends StatelessWidget {
  const OrderItemsGrid({super.key, required this.lines});

  final List<OrderLine> lines;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 10.0;
        final columns = box.maxWidth >= 560 ? 3 : 2;
        final tile = (box.maxWidth - gap * (columns - 1)) / columns;
        final text = MediaQuery.textScalerOf(context).scale(96);
        return GridView.builder(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: lines.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: gap,
            mainAxisSpacing: gap,
            mainAxisExtent: tile + text,
          ),
          itemBuilder: (_, i) => OrderItemTile(line: lines[i]),
        );
      },
    );
  }
}

class OrderItemTile extends StatelessWidget {
  const OrderItemTile({super.key, required this.line});

  final OrderLine line;

  @override
  Widget build(BuildContext context) {
    final l = line;
    final id = l.itemId;
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: id == null ? null : () => context.push(Routes.product(id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: AppColors.surfaceAlt,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: AppNetworkImage(
                        l.thumbnailUrl,
                        fit: BoxFit.contain,
                        placeholderIcon: Icons.build_outlined,
                      ),
                    ),
                  ),
                  if (l.backorderQuantity > 0)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: AppColors.orangeDark, borderRadius: BorderRadius.circular(20)),
                        child: const Text(
                          'Pré-commande',
                          style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  if (l.quantity > 1)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: AppColors.brand, borderRadius: BorderRadius.circular(20)),
                        child: Text(
                          '× ${l.quantity}',
                          style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.designation,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.25),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l.reference,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                    const Spacer(),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        Fmt.price(l.lineTotal),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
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

/// Miniatures des articles (liste des commandes) : jusqu'à [max] photos, puis « +n ».
class OrderThumbStrip extends StatelessWidget {
  const OrderThumbStrip({super.key, required this.lines, this.max = 4, this.size = 58});

  final List<OrderLine> lines;
  final int max;
  final double size;

  @override
  Widget build(BuildContext context) {
    final shown = lines.length > max ? lines.take(max - 1).toList() : lines;
    final more = lines.length - shown.length;
    Widget box(Widget child) => Container(
      width: size,
      height: size,
      margin: const EdgeInsets.only(right: 8),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
    return Row(
      children: [
        for (final l in shown)
          box(
            Stack(
              fit: StackFit.expand,
              children: [
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: AppNetworkImage(l.thumbnailUrl, fit: BoxFit.contain, placeholderIcon: Icons.build_outlined),
                ),
                if (l.quantity > 1)
                  Positioned(
                    right: 3,
                    bottom: 3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(color: AppColors.brand, borderRadius: BorderRadius.circular(8)),
                      child: Text(
                        '×${l.quantity}',
                        style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        if (more > 0)
          box(
            Center(
              child: Text(
                '+$more',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.muted),
              ),
            ),
          ),
      ],
    );
  }
}
