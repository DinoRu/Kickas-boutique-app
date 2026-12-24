import 'package:flutter/gestures.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/push/push_registrar.dart';
import '../../../../core/bloc/load_status.dart';
import '../../../../core/config/env.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/support/support_links.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../../../shared/widgets/price_text.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../account/presentation/pages/address_form_page.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../domain/entities/checkout.dart';
import '../bloc/cart_bloc.dart';
import '../bloc/checkout_cubit.dart';
import '../delivery_dates.dart';

/// Validation de la commande, en blocs : réception (point relais / livraison), envoi, paiement,
/// note, total et acceptation des conditions, puis un grand bouton « Passer la commande ».
class CheckoutPage extends StatelessWidget {
  const CheckoutPage({super.key, this.buyNow});

  /// Achat immédiat d'une pièce (sinon : les articles cochés du panier).
  final BuyNowItem? buyNow;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      // Panier : seulement les articles cochés (les autres restent dans le panier).
      create: (_) => CheckoutCubit(
        sl(),
        buyNow: buyNow,
        itemIds: buyNow == null ? context.read<CartBloc>().state.selectedIds : null,
      )..load(),
      child: const _CheckoutView(),
    );
  }
}

/// Ce qui est commandé, quelle que soit l'origine (panier ou achat immédiat).
class _Summary {
  const _Summary({
    required this.thumbnails,
    required this.count,
    required this.total,
    this.listTotal,
    this.deliveryDays,
  });

  final List<String?> thumbnails;
  final int count;
  final num? total;

  /// Total au prix public, quand des prix pro s'appliquent (barré).
  final num? listTotal;
  final int? deliveryDays;

  factory _Summary.of(BuildContext context, BuyNowItem? buyNow) {
    if (buyNow != null) {
      return _Summary(thumbnails: [buyNow.thumbnailUrl], count: buyNow.quantity, total: buyNow.totalTtc);
    }
    final s = context.watch<CartBloc>().state;
    final lines = s.selectedLines;
    final days = [for (final l in lines) ?l.deliveryDays];
    final savings = s.cart.isPro ? s.selectedSavings : 0;
    return _Summary(
      thumbnails: [for (final l in lines) l.thumbnailUrl],
      count: s.selectedCount,
      total: s.selectedTotal,
      listTotal: savings > 0 ? s.selectedTotal + savings : null,
      deliveryDays: days.isEmpty ? null : days.reduce((a, b) => a > b ? a : b),
    );
  }
}

class _CheckoutView extends StatefulWidget {
  const _CheckoutView();

  @override
  State<_CheckoutView> createState() => _CheckoutViewState();
}

class _CheckoutViewState extends State<_CheckoutView> {
  final _notes = TextEditingController();
  bool _accepted = false;

  @override
  void dispose() {
    // _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final buyNow = context.read<CheckoutCubit>().buyNow;
    final sum = _Summary.of(context, buyNow);
    final n = sum.count;
    final subtitle = [n > 1 ? '$n articles' : '1 article', if (sum.total != null) Fmt.price(sum.total)].join(' · ');
    return BlocConsumer<CheckoutCubit, CheckoutState>(
      listener: (context, state) {
        if (state.error != null && state.status.isSuccess) {
          showSnack(context, state.error!, error: true);
        }
        if (state.placed != null) {
          // Articles commandés retirés du panier côté serveur (l'achat immédiat, lui, n'y touche pas).
          if (buyNow == null) context.read<CartBloc>().add(const CartLoaded());
          final placed = state.placed!;
          // « Maintenant » : le paiement s'ouvre dès l'arrivée sur la commande.
          // À la livraison ou au retrait : rien à payer ici, la commande est enregistrée.
          final payNow = state.paymentMethod == PaymentMethod.mobileMoney;
          showSnack(
            context,
            payNow
                ? 'Commande ${placed.orderNumber} enregistrée : finalisez le paiement'
                : state.fulfillment == Fulfillment.delivery
                ? 'Commande ${placed.orderNumber} enregistrée : vous paierez à la livraison'
                : 'Commande ${placed.orderNumber} enregistrée : vous paierez au retrait',
          );
          context.go(payNow ? '${Routes.order(placed.id)}?payer=1' : Routes.order(placed.id));
          // Commande passée : le bon moment pour proposer d'en suivre l'avancement.
          sl<PushRegistrar>().askAndRegister();
        }
      },
      builder: (context, state) {
        final cubit = context.read<CheckoutCubit>();
        return Scaffold(
          appBar: AppBar(
            centerTitle: true,
            title: Column(
              children: [
                Text(buyNow != null ? 'Acheter maintenant' : 'Validation'),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12.5, color: AppColors.muted, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          body: switch (state.status) {
            LoadStatus.failure => ErrorView(message: state.error ?? '', onRetry: cubit.load),
            LoadStatus.success => ListView(
              padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
              children: [
                _Block(
                  child: _Reception(state: state, summary: sum),
                ),
                _Block(child: _Payment(state: state)),
                _Block(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _Title('Note pour le vendeur'),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _notes,
                        minLines: 1,
                        maxLines: 3,
                        maxLength: 2000,
                        decoration: const InputDecoration(
                          hintText: 'Facultatif : repère, horaire, précision sur la pièce…',
                          counterText: '',
                        ),
                      ),
                    ],
                  ),
                ),
                _Totals(summary: sum),
                _Consent(value: _accepted, onChanged: (v) => setState(() => _accepted = v)),
              ],
            ),
            _ => const LoadingView(),
          },
          bottomNavigationBar: !state.status.isSuccess
              ? null
              : _PlaceOrderBar(
                  summary: sum,
                  hint: state.blocker ?? (_accepted ? null : 'Acceptez les conditions de vente pour commander.'),
                  submitting: state.submitting,
                  onPressed: state.blocker != null || !_accepted || state.submitting
                      ? null
                      : () => cubit.submit(notes: _notes.text),
                ),
        );
      },
    );
  }
}

/// Bloc blanc arrondi, comme les cartes du panier.
class _Block extends StatelessWidget {
  const _Block({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
    decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(22)),
    child: child,
  );
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.ink),
  );
}

/// Sélecteur en pastille à deux choix (fond gris, choix actif en blanc).
class _Segmented<T> extends StatelessWidget {
  const _Segmented({required this.value, required this.options, required this.onChanged});

  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          for (final (v, label) in options)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(v),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: v == value ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: v == value
                        ? const [BoxShadow(color: Color(0x1417123A), blurRadius: 6, offset: Offset(0, 2))]
                        : null,
                  ),
                  child: Semantics(
                    selected: v == value,
                    button: true,
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: v == value ? FontWeight.w700 : FontWeight.w500,
                        color: v == value ? AppColors.ink : AppColors.muted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Réception : point relais ou livraison, lieu choisi, puis l'envoi (date et articles).
class _Reception extends StatelessWidget {
  const _Reception({required this.state, required this.summary});

  final CheckoutState state;
  final _Summary summary;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CheckoutCubit>();
    final delivery = state.fulfillment == Fulfillment.delivery;
    final address = state.addresses.where((a) => a.id == state.addressId).firstOrNull;
    final point = state.pickupPoint;
    final (place, detail) = delivery
        ? (address?.oneLine, address == null ? null : '${address.recipient} · ${address.phone}')
        : (
            point?.name,
            point == null ? null : [point.area, point.city, point.openingHours].whereType<String>().join(' · '),
          );
    final when = DeliveryDates.short(summary.deliveryDays);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Segmented<Fulfillment>(
          value: state.fulfillment,
          options: const [(Fulfillment.pickup, 'Point relais'), (Fulfillment.delivery, 'Livraison')],
          onChanged: cubit.setFulfillment,
        ),
        const SizedBox(height: 6),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => delivery ? _pickAddress(context) : _pickPoint(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Icon(
                  delivery ? Icons.location_on_outlined : Icons.storefront_outlined,
                  color: place == null ? AppColors.orange : AppColors.muted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place ?? (delivery ? 'Ajouter une adresse de livraison' : 'Choisir un point relais'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: place == null ? FontWeight.w700 : FontWeight.w500,
                          color: place == null ? AppColors.orangeDark : AppColors.ink,
                        ),
                      ),
                      if (detail != null && detail.isNotEmpty)
                        Text(detail, style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: AppColors.muted),
              ],
            ),
          ),
        ),
        Divider(height: 18, color: AppColors.border),
        Row(
          children: [
            Expanded(
              child: Text(
                when ?? (delivery ? 'Livraison' : 'Retrait'),
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
              ),
            ),
            Text(
              summary.count > 1 ? '${summary.count} articles' : '1 article',
              style: TextStyle(fontSize: 13.5, color: AppColors.muted),
            ),
          ],
        ),
        if (when != null)
          Text(
            delivery ? 'Livraison estimée à votre adresse' : 'Disponible au point relais',
            style: TextStyle(fontSize: 12.5, color: AppColors.muted),
          ),
        const SizedBox(height: 10),
        SizedBox(
          height: 84,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: summary.thumbnails.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) => ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 66,
                child: AppNetworkImage(summary.thumbnails[i], placeholderIcon: Icons.settings_outlined),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _pickPoint(BuildContext context) async {
    final cubit = context.read<CheckoutCubit>();
    final id = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _Sheet(
        title: 'Point relais',
        children: [
          if (state.pickupPoints.isEmpty)
            Padding(
              padding: EdgeInsets.all(16),
              child: Text('Aucun point relais ouvert pour le moment.', style: TextStyle(color: AppColors.muted)),
            ),
          for (final p in state.pickupPoints)
            _Option(
              selected: p.id == state.pickupPointId,
              title: p.name,
              subtitle: [
                p.area,
                p.city,
                p.openingHours,
                if (p.acceptsCash) 'Espèces acceptées',
              ].whereType<String>().join(' · '),
              onTap: () => Navigator.pop(context, p.id),
            ),
        ],
      ),
    );
    if (id != null) cubit.setPickupPoint(id);
  }

  Future<void> _pickAddress(BuildContext context) async {
    final cubit = context.read<CheckoutCubit>();
    if (state.addresses.isEmpty) return _addAddress(context, first: true);
    final id = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _Sheet(
        title: 'Adresse de livraison',
        children: [
          for (final a in state.addresses)
            _Option(
              selected: a.id == state.addressId,
              title: '${a.label} · ${a.recipient}',
              subtitle: '${a.oneLine}\n${a.phone}',
              onTap: () => Navigator.pop(context, a.id),
            ),
          ListTile(
            leading: const Icon(Icons.add_location_alt_outlined, color: AppColors.orange),
            title: Text(
              'Ajouter une autre adresse',
              style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.orangeDark),
            ),
            onTap: () => Navigator.pop(context, ''),
          ),
        ],
      ),
    );
    if (id == null || !context.mounted) return;
    if (id.isEmpty) return _addAddress(context, first: false);
    cubit.setAddress(id);
  }

  /// Ajout d'une adresse sans quitter la validation (nom et numéro du client proposés).
  Future<void> _addAddress(BuildContext context, {required bool first}) async {
    final cubit = context.read<CheckoutCubit>();
    final user = context.read<AuthBloc>().state.user;
    final digits = (user?.phone ?? '').replaceAll(RegExp(r'\D'), '');
    final list = await Navigator.of(context).push<List<DeliveryAddress>>(
      MaterialPageRoute(
        builder: (_) => AddressFormPage(
          first: first,
          recipient: user?.fullName,
          phone: digits.length >= 10 ? digits.substring(digits.length - 10) : null,
        ),
      ),
    );
    if (list != null) cubit.addressesUpdated(list);
  }
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 8), child: _Title(title)),
          ...children,
        ],
      ),
    ),
  );
}

class _Option extends StatelessWidget {
  const _Option({required this.selected, required this.title, required this.subtitle, required this.onTap});

  final bool selected;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    leading: Icon(
      selected ? Icons.radio_button_checked : Icons.radio_button_off,
      color: selected ? AppColors.orange : AppColors.muted,
    ),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
    subtitle: subtitle.isEmpty ? null : Text(subtitle),
    isThreeLine: subtitle.contains('\n'),
  );
}

/// Paiement : maintenant (Mobile Money) ou au retrait (espèces), puis l'opérateur.
class _Payment extends StatelessWidget {
  const _Payment({required this.state});

  final CheckoutState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CheckoutCubit>();
    final now = state.paymentMethod == PaymentMethod.mobileMoney;
    final delivery = state.fulfillment == Fulfillment.delivery;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Title('Quand voulez-vous payer ?'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Pill(label: 'Maintenant', selected: now, onTap: () => cubit.setPaymentMethod(PaymentMethod.mobileMoney)),
            _Pill(
              label: 'Au retrait',
              selected: !now && !delivery,
              onTap: state.cashAtPickupAllowed ? () => cubit.setPaymentMethod(PaymentMethod.cash) : null,
            ),
            _Pill(
              label: 'À la livraison',
              selected: !now && delivery,
              onTap: state.cashOnDeliveryAllowed ? () => cubit.setPaymentMethod(PaymentMethod.cash) : null,
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            delivery
                ? 'Au retrait : uniquement en point relais.'
                : state.cashAtPickupAllowed
                ? 'À la livraison : uniquement avec la livraison à domicile.'
                : 'Ce point relais n\'accepte pas les espèces.',
            style: TextStyle(fontSize: 12.5, color: AppColors.muted),
          ),
        ),
        const SizedBox(height: 18),
        _Title(
          now
              ? 'Moyen de paiement'
              : delivery
              ? 'Paiement à la livraison'
              : 'Paiement au retrait',
        ),
        const SizedBox(height: 12),
        if (now)
          SizedBox(
            height: 100,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: PaymentOperator.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final o = PaymentOperator.values[i];
                return _OperatorCard(operator: o, selected: state.operator == o, onTap: () => cubit.setOperator(o));
              },
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(16)),
            child: Row(
              children: [
                Icon(Icons.payments_outlined, color: AppColors.green),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    delivery
                        ? 'Vous payez en espèces au livreur, à la réception de votre commande. '
                              'Préparez si possible l\'appoint.'
                        : 'Vous payez en espèces en retirant votre commande au point relais.',
                    style: TextStyle(color: AppColors.ink, height: 1.35),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.selected, this.onTap});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: selected ? AppColors.orangeSoft : AppColors.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: selected ? AppColors.orange : Colors.transparent, width: 1.6),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: enabled || selected ? AppColors.ink : AppColors.faint,
            ),
          ),
        ),
      ),
    );
  }
}

/// Carte d'opérateur Mobile Money (pastille de couleur et nom).
class _OperatorCard extends StatelessWidget {
  const _OperatorCard({required this.operator, required this.selected, required this.onTap});

  final PaymentOperator operator;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Logos fournis par Kickas (Wave, Orange Money).
    final (color, initials, logo) = switch (operator) {
      PaymentOperator.wave => (const Color(0xFF1DC8F2), 'W', 'assets/payments/wave.png'),
      PaymentOperator.orange => (const Color(0xFFFF7900), 'OM', 'assets/payments/orange_money.png'),
    };
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.orangeSoft : AppColors.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: selected ? AppColors.orange : Colors.transparent, width: 1.6),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            width: 132,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    SizedBox(
                      height: 30,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.asset(
                          logo,
                          fit: BoxFit.contain,
                          semanticLabel: operator.label,
                          // Image absente (build incomplet) : pastille de couleur à la place.
                          errorBuilder: (_, _, _) => Container(
                            width: 30,
                            alignment: Alignment.center,
                            color: color,
                            child: Text(
                              initials,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (selected) const Icon(Icons.check_circle_rounded, size: 20, color: AppColors.orange),
                  ],
                ),
                Text(
                  operator.label,
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Total et détail (TTC : pas de HT / TVA côté client).
class _Totals extends StatelessWidget {
  const _Totals({required this.summary});

  final _Summary summary;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    Widget row(String label, String value, {Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: TextStyle(fontSize: 15, color: AppColors.muted)),
          ),
          Text(value, style: TextStyle(fontSize: 15, color: color ?? AppColors.muted)),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Total',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ink),
                ),
              ),
              Text(
                s.total == null ? '—' : Fmt.price(s.total),
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.ink),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (s.total != null)
            row(s.count > 1 ? '${s.count} articles' : '1 article', Fmt.price(s.listTotal ?? s.total)),
          if (s.listTotal != null && s.total != null)
            row('Remise pro', '−${Fmt.price(s.listTotal! - s.total!)}', color: AppColors.pro),
        ],
      ),
    );
  }
}

/// Acceptation des conditions de vente (obligatoire pour commander).
class _Consent extends StatefulWidget {
  const _Consent({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  State<_Consent> createState() => _ConsentState();
}

class _ConsentState extends State<_Consent> {
  late final _terms = TapGestureRecognizer()..onTap = () => openExternal(context, Uri.parse(Env.termsUrl));
  late final _privacy = TapGestureRecognizer()..onTap = () => openExternal(context, Uri.parse(Env.privacyUrl));

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final link = TextStyle(color: AppColors.orangeDark, fontWeight: FontWeight.w600);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            checked: widget.value,
            label: 'J\'accepte les conditions de vente',
            child: GestureDetector(
              onTap: () => widget.onChanged(!widget.value),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: widget.value ? AppColors.orange : AppColors.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: widget.value ? AppColors.orange : AppColors.faint, width: 1.6),
                ),
                child: widget.value ? const Icon(Icons.check_rounded, size: 19, color: Colors.white) : null,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: GestureDetector(
              onTap: () => widget.onChanged(!widget.value),
              child: Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'J\'accepte les '),
                    TextSpan(text: 'conditions générales de vente', style: link, recognizer: _terms),
                    const TextSpan(text: ' de Kickas et sa '),
                    TextSpan(text: 'politique de confidentialité', style: link, recognizer: _privacy),
                    const TextSpan(text: '.'),
                  ],
                ),
                style: TextStyle(fontSize: 13.5, height: 1.4, color: AppColors.muted),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bas d'écran : grand bouton « Passer la commande » avec le total (et le prix public barré).
class _PlaceOrderBar extends StatelessWidget {
  const _PlaceOrderBar({required this.summary, required this.submitting, this.hint, this.onPressed});

  final _Summary summary;
  final bool submitting;
  final String? hint;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: [BoxShadow(color: Color(0x1417123A), blurRadius: 18, offset: Offset(0, -4))],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (hint != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    hint!,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppColors.muted),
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
                  onPressed: onPressed,
                  child: submitting
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                        )
                      : Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Passer la commande',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Ancien total au-dessus du nouveau : le libellé du bouton garde sa place.
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                if (s.listTotal != null)
                                  PriceText(
                                    Fmt.price(s.listTotal),
                                    maxShare: 0.36,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      height: 1.1,
                                      decoration: TextDecoration.lineThrough,
                                      decorationColor: Colors.white70,
                                      color: Colors.white70,
                                    ),
                                  ),
                                if (s.total != null)
                                  PriceText(
                                    Fmt.price(s.total),
                                    maxShare: 0.36,
                                    style: const TextStyle(fontSize: 18, height: 1.15, fontWeight: FontWeight.w900),
                                  ),
                              ],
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
