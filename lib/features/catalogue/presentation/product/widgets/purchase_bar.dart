import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/theme/app_colors.dart';
import '../../../../cart/presentation/bloc/cart_bloc.dart';
import '../../../domain/entities/product.dart';

/// Barre d'achat fixe : « Ajouter au panier » et « Acheter maintenant »
/// (« Pré-commander » quand la pièce est en rupture).
class PurchaseBar extends StatelessWidget {
  const PurchaseBar({
    super.key,
    required this.product,
    required this.onAddToCart,
    required this.onBuyNow,
    required this.onAskSeller,
  });

  final Product product;
  final VoidCallback onAddToCart;
  final VoidCallback onBuyNow;
  final VoidCallback onAskSeller;

  @override
  Widget build(BuildContext context) {
    final busy = context.select((CartBloc b) => b.state.busyItems.contains(product.id));
    final inCart = context.select((CartBloc b) => b.state.cart.quantityOf(product.id));
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [BoxShadow(color: Color(0x1417123A), blurRadius: 16, offset: Offset(0, -4))],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: !product.orderable
              ? Row(
                  children: [
                    const Expanded(
                      child: Text('Pièce momentanément indisponible', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    FilledButton.tonal(onPressed: onAskSeller, child: const Text('Demander au vendeur')),
                  ],
                )
              : Row(
                  children: [
                    _ChatAction(onTap: onAskSeller),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          side: BorderSide(color: AppColors.ink, width: 1.5),
                        ),
                        onPressed: busy ? null : onAddToCart,
                        child: busy
                            ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
                            : FittedBox(child: Text(inCart > 0 ? 'Ajouter ($inCart)' : 'Ajouter au panier')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: onBuyNow,
                        child: FittedBox(child: Text(product.preorder ? 'Pré-commander' : 'Acheter maintenant')),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// « Discuter » : bulle en dégradé violet avec un point vert « en ligne ».
class _ChatAction extends StatelessWidget {
  const _ChatAction({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Discuter avec Allô Kickas à propos de cette pièce',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          width: 60,
          height: 52,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF6D5DF5), AppColors.pro],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.pro.withValues(alpha: 0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.forum_rounded, size: 17, color: Colors.white),
                  ),
                  // En ligne : l'équipe répond en général dans l'heure.
                  Positioned(
                    right: -1,
                    bottom: -1,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: const Color(0xFF22C55E),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.surface, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              // Une ligne, réduite si la police du téléphone est grande.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Discuter',
                  maxLines: 1,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
