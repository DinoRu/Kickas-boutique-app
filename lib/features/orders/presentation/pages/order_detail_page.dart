import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/bloc/load_status.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../domain/entities/order.dart';
import '../bloc/order_detail_cubit.dart';
import '../widgets/order_items_grid.dart';
import '../widgets/order_status_chip.dart';
import '../widgets/payment_sheet.dart';
import '../widgets/pickup_pass.dart';

class OrderDetailPage extends StatelessWidget {
  const OrderDetailPage({super.key, required this.orderId, this.payNow = false});

  final String orderId;

  /// Arrivée depuis la validation avec « Payer maintenant » : le paiement s'ouvre tout de suite.
  final bool payNow;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => OrderDetailCubit(sl(), orderId)..load(),
      child: _OrderView(payNow: payNow),
    );
  }
}

class _OrderView extends StatefulWidget {
  const _OrderView({this.payNow = false});

  final bool payNow;

  @override
  State<_OrderView> createState() => _OrderViewState();
}

class _OrderViewState extends State<_OrderView> with WidgetsBindingObserver {
  bool _awaitingPayment = false;

  /// Le paiement automatique (après la validation) n'est lancé qu'une fois.
  late bool _autoPay = widget.payNow;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Retour de la page de paiement : on relit le statut sur l'API.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _awaitingPayment) {
      _awaitingPayment = false;
      context.read<OrderDetailCubit>().refreshPayment();
    }
  }

  Future<void> _confirm(String title, String message, VoidCallback action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Retour')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirmer')),
        ],
      ),
    );
    if (ok ?? false) action();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<OrderDetailCubit, OrderDetailState>(
      listener: (context, state) async {
        if (state.message != null) showSnack(context, state.message!);
        if (state.error != null) showSnack(context, state.error!, error: true);
        final order = state.order;
        if (_autoPay && order != null && state.status.isSuccess) {
          _autoPay = false;
          if (order.canPay) context.read<OrderDetailCubit>().pay();
        }
        final payment = state.payment;
        if (payment != null && order != null) {
          final cubit = context.read<OrderDetailCubit>();
          if (payment.isTest) {
            // Serveur en mode test : paiement simulé ici, sans navigateur.
            final outcome = await showTestPaymentSheet(context, order: order);
            await cubit.simulatePayment(payment, outcome ?? 'cancel');
            return;
          }
          // Page sécurisée de l'agrégateur, dans l'application ; au retour, le statut est relu.
          _awaitingPayment = true;
          final ok = await launchUrl(Uri.parse(payment.url), mode: LaunchMode.inAppBrowserView);
          if (!ok && context.mounted) showSnack(context, "Impossible d'ouvrir la page de paiement.", error: true);
        }
      },
      builder: (context, state) {
        final order = state.order;
        final cubit = context.read<OrderDetailCubit>();
        return Scaffold(
          appBar: AppBar(title: Text(order?.orderNumber ?? 'Commande')),
          body: switch (state.status) {
            LoadStatus.failure => ErrorView(message: state.error ?? '', onRetry: cubit.load),
            _ when order == null => const LoadingView(),
            _ => RefreshIndicator(
              onRefresh: cubit.load,
              child: _Body(order: order),
            ),
          },
          bottomNavigationBar: order == null ? null : _Actions(order: order, busy: state.busy, confirm: _confirm),
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final o = order;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Passée le ${Fmt.date(o.orderDate ?? o.createdAt)}',
                style: TextStyle(color: AppColors.muted),
              ),
            ),
            OrderStatusChip(order: o),
          ],
        ),
        const SizedBox(height: 14),
        if (o.status != OrderStatus.cancelled) _Timeline(order: o),
        if (o.pickupCode != null && o.isPickup) ...[const SizedBox(height: 14), PickupPass(order: o)],
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(o.isPickup ? 'Retrait' : 'Livraison', style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(o.isPickup ? (o.pickupPointName ?? 'Point de retrait') : (o.deliveryAddress ?? '—')),
                if (o.courierName != null) ...[
                  const SizedBox(height: 6),
                  Text('Livreur : ${o.courierName}${o.courierPhone != null ? ' · ${o.courierPhone}' : ''}'),
                ],
                if (!o.isPickup &&
                    o.paymentMethod == 'cash' &&
                    o.paymentStatus != OrderPaymentStatus.paid &&
                    o.status != OrderStatus.cancelled) ...[
                  const SizedBox(height: 6),
                  Text(
                    'À régler en espèces au livreur : ${Fmt.price(o.totalTtc)}',
                    style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.orangeDark),
                  ),
                ],
                if (o.estimatedDeliveryDate != null && o.status != OrderStatus.delivered)
                  Text('Prévue le ${Fmt.date(o.estimatedDeliveryDate)}', style: TextStyle(color: AppColors.muted)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          o.lines.length > 1 ? 'Articles commandés (${o.lines.length})' : 'Article commandé',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        OrderItemsGrid(lines: o.lines),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                _kv('Articles (${o.lines.fold<int>(0, (n, l) => n + l.quantity)})', Fmt.price(o.totalTtc + o.discount)),
                // Prix toutes taxes comprises : pas de détail HT / TVA côté client.
                if (o.discount > 0) _kv('Remise', '−${Fmt.price(o.discount)}'),
                _kv('Total', Fmt.price(o.totalTtc), bold: true),
                _kv('Paiement', o.paymentStatus.label),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _kv(String k, String v, {bool bold = false}) {
    final st = TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w500, fontSize: bold ? 16 : 14);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(k, style: st)),
          Text(v, style: st),
        ],
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final steps = order.steps;
    final current = steps.indexOf(order.status);
    return Row(
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          Expanded(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: i <= current ? AppColors.green : AppColors.border,
                  child: Icon(
                    i <= current ? Icons.check : Icons.circle,
                    size: i <= current ? 16 : 6,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  order.isPickup && steps[i] == OrderStatus.delivered ? 'Retirée' : steps[i].label,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, fontWeight: i == current ? FontWeight.w800 : FontWeight.w500),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.order, required this.busy, required this.confirm});

  final Order order;
  final bool busy;
  final Future<void> Function(String, String, VoidCallback) confirm;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<OrderDetailCubit>();
    final buttons = <Widget>[
      if (order.canPay)
        FilledButton(
          onPressed: busy ? null : cubit.pay,
          child: Text(busy ? '…' : 'Payer ${Fmt.price(order.totalTtc)}'),
        ),
      if (order.canConfirmReception)
        FilledButton(
          onPressed: busy
              ? null
              : () => confirm('Confirmer la réception', 'Vous avez bien reçu votre commande ?', cubit.confirmReceived),
          child: const Text("J'ai reçu ma commande"),
        ),
      if (order.canCancel)
        OutlinedButton(
          onPressed: busy ? null : () => confirm('Annuler la commande', 'Cette action est définitive.', cubit.cancel),
          child: const Text('Annuler la commande'),
        ),
    ];
    if (buttons.isEmpty) return const SizedBox.shrink();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(mainAxisSize: MainAxisSize.min, spacing: 8, children: buttons),
      ),
    );
  }
}
