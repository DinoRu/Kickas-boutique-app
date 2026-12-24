import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/bloc/load_status.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/price_text.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../domain/entities/order.dart';
import '../bloc/orders_list_bloc.dart';
import '../widgets/order_items_grid.dart';

/// Filtre de la liste : toutes, en cours (à suivre), terminées (livrées, retirées, annulées).
enum OrdersFilter {
  all('Toutes'),
  active('En cours'),
  done('Terminées');

  const OrdersFilter(this.label);
  final String label;

  bool keeps(Order o) => switch (this) {
    OrdersFilter.all => true,
    OrdersFilter.active => !o.isFinished,
    OrdersFilter.done => o.isFinished,
  };
}

extension on Order {
  bool get isFinished => status == OrderStatus.delivered || status == OrderStatus.cancelled;
}

class OrdersPage extends StatelessWidget {
  const OrdersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(create: (_) => OrdersListBloc(sl())..add(const OrdersRequested()), child: const _OrdersView());
  }
}

class _OrdersView extends StatefulWidget {
  const _OrdersView();

  @override
  State<_OrdersView> createState() => _OrdersViewState();
}

class _OrdersViewState extends State<_OrdersView> {
  OrdersFilter _filter = OrdersFilter.all;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text('Mes commandes', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: BlocBuilder<OrdersListBloc, OrdersListState>(
        builder: (context, state) {
          final bloc = context.read<OrdersListBloc>();
          if (state.status.isLoading || state.status == LoadStatus.initial) return const LoadingView();
          if (state.status.isFailure && state.orders.isEmpty) {
            return ErrorView(message: state.error ?? '', onRetry: () => bloc.add(const OrdersRequested()));
          }
          if (state.orders.isEmpty) {
            return EmptyView(
              icon: Icons.receipt_long_outlined,
              title: 'Aucune commande pour le moment',
              message: 'Vos commandes et leur suivi apparaîtront ici.',
              action: FilledButton(
                onPressed: () => context.go(Routes.catalogue),
                child: const Text('Parcourir le catalogue'),
              ),
            );
          }
          final orders = state.orders.where(_filter.keeps).toList();
          final counts = {for (final f in OrdersFilter.values) f: state.orders.where(f.keeps).length};
          return Column(
            children: [
              _FilterBar(selected: _filter, counts: counts, onSelect: (f) => setState(() => _filter = f)),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async => bloc.add(const OrdersRequested()),
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (n) {
                      if (n.metrics.extentAfter < 400) bloc.add(const OrdersNextPageRequested());
                      return false;
                    },
                    child: orders.isEmpty
                        ? ListView(
                            padding: const EdgeInsets.all(32),
                            children: [
                              Text(
                                _filter == OrdersFilter.active
                                    ? 'Aucune commande en cours'
                                    : 'Aucune commande terminée',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.muted, fontSize: 15),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(10, 10, 10, 28),
                            itemCount: orders.length + (state.loadingMore ? 1 : 0),
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (context, i) {
                              if (i >= orders.length) return const LoadingView();
                              final o = orders[i];
                              return OrderCard(order: o, onTap: () => context.push(Routes.order(o.id)));
                            },
                          ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.selected, required this.counts, required this.onSelect});

  final OrdersFilter selected;
  final Map<OrdersFilter, int> counts;
  final ValueChanged<OrdersFilter> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final f in OrdersFilter.values) ...[
              Semantics(
                button: true,
                selected: f == selected,
                child: Material(
                  color: f == selected ? AppColors.brand : AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onSelect(f),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      child: Text(
                        '${f.label}  ${counts[f] ?? 0}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: f == selected ? Colors.white : AppColors.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ],
        ),
      ),
    );
  }
}

/// Couleur du statut : vert terminé, rouge annulé, orange à faire, violet en cours.
Color orderStatusColor(Order o) => switch (o.status) {
  OrderStatus.delivered => AppColors.green,
  OrderStatus.cancelled => AppColors.danger,
  OrderStatus.ready => AppColors.green,
  OrderStatus.pending || OrderStatus.offered => AppColors.orangeDark,
  _ => AppColors.pro,
};

/// Carte d'une commande : numéro et statut, date et articles, mode de remise, total,
/// et la prochaine étape à faire s'il y en a une.
class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.order, required this.onTap});

  final Order order;
  final VoidCallback onTap;

  /// Ce que le client doit faire, ou à quoi s'attendre.
  (IconData, String, Color)? get _next {
    final o = order;
    if (o.status == OrderStatus.cancelled) return null;
    if (o.status == OrderStatus.offered) return (Icons.local_offer_outlined, 'Offre de prix à valider', AppColors.pro);
    if (o.canPay) return (Icons.payments_outlined, 'Paiement à finaliser', AppColors.orangeDark);
    if (o.status == OrderStatus.ready) {
      return (Icons.qr_code_2_rounded, 'Prête : présentez votre QR code au comptoir', AppColors.green);
    }
    if (o.canConfirmReception) return (Icons.inventory_2_outlined, 'Reçue ? Confirmez la réception', AppColors.pro);
    if (o.status == OrderStatus.shipped && o.paymentMethod == 'cash') {
      return (Icons.payments_outlined, 'À régler en espèces au livreur', AppColors.orangeDark);
    }
    if (!o.isFinished && o.estimatedDeliveryDate != null) {
      final when = DateFormat('EEEE d MMMM', 'fr_FR').format(o.estimatedDeliveryDate!);
      return (Icons.schedule_rounded, '${o.isPickup ? 'Prête' : 'Livraison'} prévue $when', AppColors.muted);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final o = order;
    final color = orderStatusColor(o);
    final date = o.orderDate ?? o.createdAt;
    final lines = o.lines;
    final next = _next;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      o.orderNumber,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: _StatusPill(label: o.statusLabel, color: color),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                [
                  if (date != null) DateFormat('d MMM yyyy', 'fr_FR').format(date),
                  '${o.itemCount} article${o.itemCount > 1 ? 's' : ''}',
                ].join(' · '),
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              if (lines.isNotEmpty) ...[
                const SizedBox(height: 12),
                OrderThumbStrip(lines: lines),
                const SizedBox(height: 10),
                for (final l in lines.take(1))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      '${l.quantity} × ${l.designation}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14.5, color: AppColors.ink),
                    ),
                  ),
                if (lines.length > 1)
                  Text(
                    '+ ${lines.length - 1} autre${lines.length > 2 ? 's' : ''} pièce${lines.length > 2 ? 's' : ''}',
                    style: TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
              ],
              Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1, color: AppColors.border),
              ),
              Row(
                children: [
                  Icon(
                    o.isPickup ? Icons.storefront_outlined : Icons.local_shipping_outlined,
                    size: 18,
                    color: AppColors.muted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      o.isPickup ? 'Retrait${o.pickupPointName != null ? ' · ${o.pickupPointName}' : ''}' : 'Livraison',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13.5, color: AppColors.muted),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PriceText(
                    Fmt.price(o.totalTtc),
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.ink),
                  ),
                ],
              ),
              if (next != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: next.$3 == AppColors.muted ? AppColors.background : next.$3.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(next.$1, size: 18, color: next.$3),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _cap(next.$2),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: next.$3 == AppColors.muted ? AppColors.ink : next.$3,
                          ),
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, size: 20, color: next.$3),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color),
            ),
          ),
        ],
      ),
    );
  }
}
