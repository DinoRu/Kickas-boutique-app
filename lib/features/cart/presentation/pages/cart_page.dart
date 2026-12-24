import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/error/app_exception.dart';
import '../../../auth/presentation/guest.dart';
import '../../../../app/router/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/bloc/load_status.dart';
import '../../../../core/config/env.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../../../shared/widgets/price_text.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../domain/entities/cart.dart';
import '../../domain/entities/checkout.dart';
import '../../domain/repositories/cart_repository.dart';
import '../../../catalogue/domain/entities/product.dart' show preorderMax;
import '../bloc/cart_bloc.dart';
import '../delivery_dates.dart';

/// Panier façon grandes boutiques en ligne : adresse de livraison en tête, articles à cocher
/// (seuls les cochés sont commandés), prix en avant, « Acheter » par article, et un grand
/// bouton « Commander · N » avec le total.
class CartPage extends StatelessWidget {
  const CartPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BlocConsumer<CartBloc, CartState>(
        listenWhen: (a, b) => b.notice != null && a.notice != b.notice && b.notice!.isError,
        listener: (context, state) => showSnack(context, state.notice!.message, error: true),
        builder: (context, state) {
          final Widget body;
          if (state.status == LoadStatus.loading || state.status == LoadStatus.initial) {
            body = const LoadingView();
          } else if (state.status.isFailure && state.cart.isEmpty) {
            body = ErrorView(
              message: state.notice?.message ?? '',
              onRetry: () => context.read<CartBloc>().add(const CartLoaded()),
            );
          } else if (state.cart.isEmpty) {
            body = const _EmptyCart();
          } else {
            body = RefreshIndicator(
              onRefresh: () async => context.read<CartBloc>().add(const CartLoaded()),
              child: ListView(
                padding: const EdgeInsets.only(bottom: 16),
                children: [
                  _SelectionBar(state: state),
                  for (final line in state.cart.lines)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: _LineCard(
                        line: line,
                        selected: state.isSelected(line.itemId),
                        busy: state.busyItems.contains(line.itemId),
                      ),
                    ),
                ],
              ),
            );
          }
          return Column(
            children: [
              const _AddressHeader(),
              Expanded(child: body),
            ],
          );
        },
      ),
      bottomNavigationBar: BlocBuilder<CartBloc, CartState>(
        builder: (context, state) => state.cart.isEmpty ? const SizedBox.shrink() : _CheckoutBar(state: state),
      ),
    );
  }
}

/// « Livraison à … » : l'adresse par défaut, modifiable d'un toucher.
class _AddressHeader extends StatefulWidget {
  const _AddressHeader();

  @override
  State<_AddressHeader> createState() => _AddressHeaderState();
}

class _AddressHeaderState extends State<_AddressHeader> {
  DeliveryAddress? _address;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await sl<CartRepository>().addresses();
      if (!mounted) return;
      setState(() {
        _address = list.where((a) => a.isDefault).firstOrNull ?? list.firstOrNull;
        _loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = _address;
    final text = !_loaded ? '' : (a == null ? 'Ajouter une adresse de livraison' : a.oneLine);
    return Material(
      color: AppColors.surface,
      child: SafeArea(
        bottom: false,
        child: InkWell(
          onTap: () async {
            await context.push(Routes.addresses);
            _load();
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              children: [
                const Icon(Icons.location_on_outlined, size: 22, color: AppColors.orange),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Livraison à',
                        style: TextStyle(fontSize: 12, color: AppColors.muted, fontWeight: FontWeight.w500),
                      ),
                      Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.ink),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// « Tout » + partager / retirer la sélection.
class _SelectionBar extends StatelessWidget {
  const _SelectionBar({required this.state});

  final CartState state;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<CartBloc>();
    final none = state.noneSelected;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(6, 2, 6, 2),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(20)),
      child: Row(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => bloc.add(CartAllToggled(!state.allSelected)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 10, 6),
              child: Row(
                children: [
                  _Check(value: state.allSelected),
                  const SizedBox(width: 10),
                  Text(
                    state.allSelected ? 'Tout ($_n)' : 'Tout sélectionner',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.ink),
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Partager la sélection',
            onPressed: none ? null : () => _shareSelection(context, state.selectedLines),
            icon: const Icon(Icons.ios_share_rounded),
            color: AppColors.muted,
          ),
          IconButton(
            tooltip: 'Retirer la sélection',
            onPressed: none ? null : () => _confirmRemoveSelected(context, state),
            icon: const Icon(Icons.delete_outline_rounded),
            color: AppColors.muted,
          ),
        ],
      ),
    );
  }

  int get _n => state.cart.lines.length;

  void _shareSelection(BuildContext context, List<CartLine> lines) {
    final text = [
      for (final l in lines) '• ${l.designation} (réf. ${l.reference}) — ${Fmt.price(l.unitPrice)}',
      '',
      for (final l in lines) '${Env.siteUrl}${Routes.product(l.itemId)}',
    ].join('\n');
    final size = MediaQuery.sizeOf(context);
    SharePlus.instance.share(
      ShareParams(
        text: 'Ma sélection Kickas :\n$text',
        sharePositionOrigin: Rect.fromCenter(center: size.center(Offset.zero), width: 1, height: 1),
      ),
    );
  }

  Future<void> _confirmRemoveSelected(BuildContext context, CartState state) async {
    final bloc = context.read<CartBloc>();
    final lines = state.selectedLines;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(lines.length > 1 ? 'Retirer ${lines.length} articles ?' : 'Retirer cet article ?'),
        content: const Text('Ils seront retirés de votre panier.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Retirer'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    bloc.add(const CartSelectedRemoved());
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(lines.length > 1 ? '${lines.length} articles retirés' : 'Article retiré'),
          persist: false,
          action: SnackBarAction(
            label: 'Annuler',
            onPressed: () {
              for (final l in lines) {
                bloc.add(CartItemAdded(l.itemId, quantity: l.quantity));
              }
            },
          ),
        ),
      );
  }
}

/// Case à cocher ronde aux couleurs de Kickas.
class _Check extends StatelessWidget {
  const _Check({required this.value, this.onImage = false});

  final bool value;
  final bool onImage;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: value ? AppColors.orange : (onImage ? Colors.white.withValues(alpha: 0.9) : Colors.white),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: value ? AppColors.orange : AppColors.faint, width: 1.6),
      ),
      child: value ? const Icon(Icons.check_rounded, size: 18, color: Colors.white) : null,
    );
  }
}

/// Retire une ligne, avec « Annuler » pour la remettre à l'identique.
void _remove(BuildContext context, CartLine line) {
  final bloc = context.read<CartBloc>();
  HapticFeedback.lightImpact();
  bloc.add(CartItemRemoved(line.itemId));
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('« ${line.designation} » retiré du panier'),
        persist: false,
        action: SnackBarAction(
          label: 'Annuler',
          onPressed: () => bloc.add(CartItemAdded(line.itemId, quantity: line.quantity)),
        ),
      ),
    );
}

enum _Menu { open, share, remove }

class _LineCard extends StatelessWidget {
  const _LineCard({required this.line, required this.selected, required this.busy});

  final CartLine line;
  final bool selected;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<CartBloc>();
    final discounted = line.listUnitPrice != null && line.unitPrice != null && line.listUnitPrice! > line.unitPrice!;
    final delivery = DeliveryDates.line(line.deliveryDays);
    final tierGap = line.nextTierMinQty == null ? 0 : line.nextTierMinQty! - line.quantity;
    final lowStock = line.stockQuantity > 0 && line.stockQuantity <= 3;
    final (statusText, statusColor) = line.issue != null
        ? (line.issue!, AppColors.danger)
        : line.backorderQuantity >= line.quantity
        ? ('Pré-commande · commandée chez le fournisseur', AppColors.orangeDark)
        : line.backorderQuantity > 0
        ? ('${line.stockQuantity} en stock, ${line.backorderQuantity} en pré-commande', AppColors.orangeDark)
        : lowStock
        ? ('Plus que ${line.stockQuantity} en stock', AppColors.orangeDark)
        : ('En stock', AppColors.greenDark);

    final card = Container(
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(20)),
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Photo, avec la case à cocher en coin.
              GestureDetector(
                onTap: () => bloc.add(CartLineToggled(line.itemId)),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(width: 96, height: 124, child: AppNetworkImage(line.thumbnailUrl)),
                    ),
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Semantics(
                        checked: selected,
                        label: selected ? 'Article sélectionné' : 'Article non sélectionné',
                        child: _Check(value: selected, onImage: true),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Wrap(
                            crossAxisAlignment: WrapCrossAlignment.end,
                            spacing: 8,
                            children: [
                              Text(
                                Fmt.price(line.unitPrice),
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: discounted ? AppColors.orangeDark : AppColors.ink,
                                ),
                              ),
                              if (discounted)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 2),
                                  child: Text(
                                    Fmt.price(line.listUnitPrice),
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: AppColors.muted,
                                      decoration: TextDecoration.lineThrough,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 36,
                          height: 32,
                          child: PopupMenuButton<_Menu>(
                            tooltip: 'Plus d\'actions',
                            padding: EdgeInsets.zero,
                            icon: Icon(Icons.more_vert_rounded, color: AppColors.muted),
                            onSelected: (m) => switch (m) {
                              _Menu.open => context.push(Routes.product(line.itemId)),
                              _Menu.share => SharePlus.instance.share(
                                ShareParams(
                                  text:
                                      '${line.designation} — ${Fmt.price(line.unitPrice)} sur Kickas\n'
                                      '${Env.siteUrl}${Routes.product(line.itemId)}',
                                ),
                              ),
                              _Menu.remove => _remove(context, line),
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(value: _Menu.open, child: Text('Voir la fiche')),
                              PopupMenuItem(value: _Menu.share, child: Text('Partager')),
                              PopupMenuItem(
                                value: _Menu.remove,
                                child: Text('Retirer du panier', style: TextStyle(color: AppColors.danger)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (line.quantity > 1)
                      Text(
                        'Total pour ${line.quantity} : ${Fmt.price(line.lineTotal)}',
                        style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                      ),
                    const SizedBox(height: 4),
                    GestureDetector(
                      onTap: () => context.push(Routes.product(line.itemId)),
                      child: Text(
                        line.designation,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, height: 1.25, color: AppColors.ink),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text('Réf. ${line.reference}', style: TextStyle(fontSize: 13, color: AppColors.muted)),
                    if (delivery != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        delivery,
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.ink),
                      ),
                    ],
                    const SizedBox(height: 1),
                    Text(
                      statusText,
                      style: TextStyle(fontSize: 13, color: statusColor, fontWeight: FontWeight.w500),
                    ),
                    if (tierGap > 0 && line.nextTierPriceTtc != null) ...[
                      const SizedBox(height: 6),
                      _TierChip(
                        label: 'Dès ${line.nextTierMinQty} : ${Fmt.price(line.nextTierPriceTtc)} l\'unité',
                        onTap: busy ? null : () => bloc.add(CartQuantityChanged(line.itemId, line.nextTierMinQty!)),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(left: 110, right: 8),
            child: Row(
              children: [
                Expanded(
                  child: _Stepper(
                    value: line.quantity,
                    // Au-delà du stock : pré-commande, dans la limite du serveur.
                    max: line.stockQuantity + preorderMax,
                    busy: busy,
                    onChanged: (q) => q <= 0 ? _remove(context, line) : bloc.add(CartQuantityChanged(line.itemId, q)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.background,
                        foregroundColor: AppColors.orangeDark,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: busy || line.issue != null || !line.available
                          ? null
                          : () => pushSignedIn(
                              context,
                              Routes.buyNow(line.itemId, line.quantity),
                              extra: BuyNowItem(
                                productId: line.itemId,
                                quantity: line.quantity,
                                designation: line.designation,
                                reference: line.reference,
                                thumbnailUrl: line.thumbnailUrl,
                                unitPriceTtc: line.unitPrice,
                              ),
                            ),
                      child: const Text('Acheter', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return Dismissible(
      key: ValueKey('cart-${line.itemId}'),
      direction: busy ? DismissDirection.none : DismissDirection.endToStart,
      onDismissed: (_) => _remove(context, line),
      background: Container(
        decoration: BoxDecoration(color: AppColors.dangerSoft, borderRadius: BorderRadius.circular(20)),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.delete_outline_rounded, color: AppColors.danger),
            SizedBox(height: 2),
            Text(
              'Retirer',
              style: TextStyle(fontSize: 12, color: AppColors.danger, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
      child: AnimatedOpacity(opacity: busy ? 0.6 : 1, duration: const Duration(milliseconds: 150), child: card),
    );
  }
}

class _TierChip extends StatelessWidget {
  const _TierChip({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.proSoft,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.sell_outlined, size: 14, color: AppColors.pro),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 12, color: AppColors.pro, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.add_rounded, size: 14, color: AppColors.pro),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sélecteur de quantité gris clair, pleine largeur.
class _Stepper extends StatelessWidget {
  const _Stepper({required this.value, required this.onChanged, this.max, this.busy = false});

  final int value;
  final int? max;
  final bool busy;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final canInc = !busy && (max == null || value < max!);
    Widget btn(IconData icon, String tip, VoidCallback? onTap) => IconButton(
      tooltip: tip,
      iconSize: 22,
      style: IconButton.styleFrom(foregroundColor: AppColors.orange, disabledForegroundColor: AppColors.faint),
      onPressed: onTap,
      icon: Icon(icon),
    );
    return Container(
      height: 44,
      decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(14)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          btn(
            value <= 1 ? Icons.delete_outline_rounded : Icons.remove_rounded,
            value <= 1 ? 'Retirer du panier' : 'Diminuer la quantité',
            busy ? null : () => onChanged(value - 1),
          ),
          busy
              ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(
                  '$value',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.ink),
                ),
          btn(Icons.add_rounded, 'Augmenter la quantité', canInc ? () => onChanged(value + 1) : null),
        ],
      ),
    );
  }
}

/// Bas d'écran : remise pro éventuelle et grand bouton « Commander · N » avec le total.
class _CheckoutBar extends StatelessWidget {
  const _CheckoutBar({required this.state});

  final CartState state;

  /// Un visiteur se connecte d'abord : son panier rejoint celui du compte. Si le compte contenait déjà
  /// d'autres pièces, il revoit le panier complet avant de commander.
  Future<void> _checkout(BuildContext context) async {
    if (isSignedIn(context)) {
      context.push(Routes.checkout);
      return;
    }
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final bloc = context.read<CartBloc>();
    final chosen = {for (final l in state.cart.lines) l.itemId: l.quantity};
    if (!await ensureSignedIn(context)) return;
    try {
      final cart = await sl<CartRepository>().fetch();
      bloc.add(const CartLoaded());
      if (mapEquals(chosen, {for (final l in cart.lines) l.itemId: l.quantity})) {
        router.push(Routes.checkout);
      } else {
        messenger.showSnackBar(
          const SnackBar(content: Text('Votre compte avait déjà des pièces au panier : vérifiez avant de commander.')),
        );
      }
    } on AppException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message), backgroundColor: AppColors.danger));
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = state.selectedCount;
    final savings = state.cart.isPro ? state.selectedSavings : 0;
    final blocked = state.noneSelected || state.selectionHasIssue;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: [BoxShadow(color: Color(0x1417123A), blurRadius: 18, offset: Offset(0, -4))],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (savings > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(color: AppColors.proSoft, borderRadius: BorderRadius.circular(10)),
                        child: Icon(Icons.workspace_premium_outlined, size: 19, color: AppColors.pro),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '−${Fmt.price(savings)} avec vos prix pro',
                              style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink),
                            ),
                            Text('Déjà déduit du total', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              if (state.selectionHasIssue)
                Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Un article coché pose problème : corrigez-le ou décochez-le.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppColors.danger, fontWeight: FontWeight.w600),
                  ),
                ),
              SizedBox(
                height: 56,
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  ),
                  onPressed: blocked ? null : () => _checkout(context),
                  child: state.noneSelected
                      ? const Text('Cochez les articles à commander', style: TextStyle(fontSize: 16))
                      : Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Commander · $n',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                              ),
                            ),
                            const SizedBox(width: 12),
                            PriceText(
                              Fmt.price(state.selectedTotal),
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                            ),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyCart extends StatelessWidget {
  const _EmptyCart();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.orange.withValues(alpha: 0.1)),
              child: const Icon(Icons.shopping_bag_outlined, size: 52, color: AppColors.orange),
            ),
            const SizedBox(height: 20),
            Text(
              'Votre panier est vide',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ink),
            ),
            const SizedBox(height: 8),
            Text(
              'Trouvez la bonne pièce par référence\nou par véhicule, puis ajoutez-la ici.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.5, height: 1.4, color: AppColors.muted),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 50),
                padding: const EdgeInsets.symmetric(horizontal: 24),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () => context.push(Routes.search),
              icon: const Icon(Icons.search_rounded),
              label: const Text('Parcourir le catalogue'),
            ),
          ],
        ),
      ),
    );
  }
}
