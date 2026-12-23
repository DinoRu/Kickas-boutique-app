import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/router/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/config/env.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/qr_matrix.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../messaging/presentation/bloc/unread_cubit.dart';
import '../../../notifications/presentation/bloc/notification_badge_cubit.dart';
import '../../../orders/domain/entities/order.dart';
import '../../../watch/presentation/watch_cubit.dart';
import '../../../orders/presentation/widgets/pickup_pass.dart';
import '../../domain/entities/profile.dart';
import '../bloc/account_cubit.dart';
import '../widgets/account_widgets.dart';

/// Onglet Compte : nom (vers le profil), résumé des achats, QR code de retrait, raccourcis et aide.
class AccountPage extends StatelessWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(create: (_) => AccountCubit(sl(), sl())..load(), child: const _AccountView());
  }
}

class _AccountView extends StatelessWidget {
  const _AccountView();

  /// Ouvre une page du compte puis recharge le résumé au retour (modifications faites là-bas).
  Future<void> _open(BuildContext context, String route) async {
    final cubit = context.read<AccountCubit>();
    await context.push(route);
    await cubit.load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: BlocConsumer<AccountCubit, AccountState>(
        listenWhen: (a, b) => b.error != null && a.error != b.error && b.profile != null,
        listener: (context, state) => showSnack(context, state.error!, error: true),
        builder: (context, state) {
          final cubit = context.read<AccountCubit>();
          if (state.status.isFailure) return ErrorView(message: state.error ?? '', onRetry: cubit.load);
          final profile = state.profile;
          if (profile == null) return const LoadingView();
          final unread = context.watch<UnreadCubit>().state;
          final notifications = context.watch<NotificationBadgeCubit>().state;
          final favorites = context.watch<WatchCubit>().state.favorites.length;
          final s = profile.stats;
          final vehicle = state.defaultVehicle;
          final address = state.defaultAddress;
          return RefreshIndicator(
            onRefresh: cubit.load,
            child: ListView(
              padding: EdgeInsets.fromLTRB(0, 0, 0, 28),
              children: [
                _Header(
                  profile: profile,
                  notifications: notifications,
                  onProfile: () => _open(context, Routes.profile),
                  onPro: () => _open(context, Routes.pro),
                  onNotifications: () => context.push(Routes.notifications),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 10,
                    children: [
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 10,
                          children: [
                            Expanded(
                              child: _StatCard(
                                value: '${s.ordersInProgress}',
                                label: s.ordersInProgress > 1 ? 'Commandes en cours' : 'Commande en cours',
                                onTap: () => context.push(Routes.orders),
                                action: 'Suivre',
                              ),
                            ),
                            Expanded(
                              child: _StatCard(
                                value: Fmt.price(s.totalSpent),
                                label: 'Total de vos achats',
                                footer: s.ordersTotal == 0
                                    ? 'Aucune commande'
                                    : '${s.ordersTotal} commande${s.ordersTotal > 1 ? 's' : ''}',
                                onTap: () => context.push(Routes.orders),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _ProBanner(status: profile.proStatus, onTap: () => _open(context, Routes.pro)),
                      SoftCard(
                        child: Column(
                          children: [
                            PlainRow(
                              title: 'Mes commandes',
                              subtitle: state.pickups.isNotEmpty
                                  ? 'À retirer : ${state.pickups.length}'
                                  : s.ordersInProgress > 0
                                  ? 'En cours : ${s.ordersInProgress}'
                                  : 'Suivi, factures, retours',
                              divider: state.pickups.isEmpty,
                              onTap: () => context.push(Routes.orders),
                            ),
                            for (final o in state.pickups.take(3)) _PickupRow(order: o),
                            PlainRow(
                              title: 'Mes favoris',
                              subtitle: favorites == 0
                                  ? 'Soyez prévenu quand leur prix baisse'
                                  : '$favorites pièce${favorites > 1 ? 's' : ''} suivie${favorites > 1 ? 's' : ''}',
                              onTap: () => context.push(Routes.favorites),
                            ),
                            PlainRow(
                              title: 'Messages',
                              subtitle: 'Vos échanges avec le vendeur',
                              badge: unread,
                              onTap: () => context.go(Routes.messages),
                            ),
                            PlainRow(
                              title: 'Mon garage',
                              subtitle: vehicle == null
                                  ? 'Ajoutez votre véhicule pour voir les pièces compatibles'
                                  : '${state.vehicles.length} véhicule${state.vehicles.length > 1 ? 's' : ''} · ${vehicleDisplayTitle(vehicle)}',
                              onTap: () => _open(context, Routes.garage),
                            ),
                            PlainRow(
                              title: 'Adresses de livraison',
                              subtitle: address == null
                                  ? 'Aucune adresse enregistrée'
                                  : '${address.label} · ${address.oneLine}',
                              onTap: () => _open(context, Routes.addresses),
                              divider: false,
                            ),
                          ],
                        ),
                      ),
                      const _HelpCard(),
                      const _Version(),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// En-tête : nom (vers le profil), statut pro et notifications.
class _Header extends StatelessWidget {
  const _Header({
    required this.profile,
    required this.notifications,
    required this.onProfile,
    required this.onPro,
    required this.onNotifications,
  });

  final Profile profile;
  final int notifications;
  final VoidCallback onProfile;
  final VoidCallback onPro;
  final VoidCallback onNotifications;

  @override
  Widget build(BuildContext context) {
    final approved = profile.proStatus == ProStatus.approved;
    return Container(
      padding: EdgeInsets.fromLTRB(8, MediaQuery.paddingOf(context).top + 10, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Semantics(
              button: true,
              label: 'Mon profil',
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: onProfile,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          profile.fullName.isNotEmpty ? profile.fullName : profile.clientName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: AppColors.faint, size: 26),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (approved)
            Flexible(
              flex: 3,
              child: Align(
                alignment: Alignment.centerRight,
                child: Material(
                  color: approved ? AppColors.pro : AppColors.proSoft,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: onPro,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (approved) ...[
                            const Icon(Icons.verified, size: 14, color: Colors.white),
                            const SizedBox(width: 4),
                          ],
                          Flexible(
                            child: Text(
                              approved ? 'Pro' : 'Devenir pro',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: approved ? Colors.white : AppColors.pro,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          IconButton(
            tooltip: 'Notifications',
            onPressed: onNotifications,
            icon: Badge(
              isLabelVisible: notifications > 0,
              label: Text('$notifications'),
              backgroundColor: AppColors.orange,
              child: const Icon(Icons.notifications_none_rounded, size: 28, color: AppColors.orange),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.value, required this.label, required this.onTap, this.action, this.footer});

  final String value;
  final String label;
  final VoidCallback onTap;
  final String? action;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      alignment: Alignment.centerLeft,
                      fit: BoxFit.scaleDown,
                      child: Text(
                        value,
                        style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: AppColors.ink),
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: AppColors.faint),
                ],
              ),
              Text(label, style: TextStyle(fontSize: 14, color: AppColors.muted)),
              const Spacer(),
              const SizedBox(height: 14),
              if (action != null)
                FilledButton(
                  onPressed: onTap,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.orange,
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: Text(action!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                )
              else if (footer != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(footer!, style: TextStyle(fontSize: 15, color: AppColors.ink)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Commande prête : petit QR code, code de retrait ; un appui l'affiche en grand pour le comptoir.
class _PickupRow extends StatelessWidget {
  const _PickupRow({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final qr = order.pickupQr;
    return InkWell(
      onTap: () => qr != null ? showPickupPassFullScreen(context, order) : context.push(Routes.order(order.id)),
      child: Container(
        margin: const EdgeInsets.only(left: 18),
        padding: const EdgeInsets.fromLTRB(0, 2, 14, 14),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text:
                          'Retirez ${order.orderNumber}${order.pickupPointName != null ? ' · ${order.pickupPointName}' : ''}'
                          ' avec ce QR code ou le code ',
                    ),
                    TextSpan(
                      text: order.pickupCode,
                      style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800, letterSpacing: 1),
                    ),
                  ],
                ),
                style: TextStyle(fontSize: 14.5, color: AppColors.muted, height: 1.35),
              ),
            ),
            if (qr != null) ...[
              const SizedBox(width: 12),
              QrMatrix(modules: qr.modules, size: 64, semanticLabel: 'QR code de retrait ${order.orderNumber}'),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProBanner extends StatelessWidget {
  const _ProBanner({required this.status, required this.onTap});

  final ProStatus status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (title, subtitle, action) = switch (status) {
      ProStatus.approved => ('Compte pro actif', 'Prix par quantité appliqués automatiquement', 'Voir'),
      ProStatus.pending => ('Demande pro en vérification', 'Réponse sous 48 h ouvrées', 'Suivre'),
      ProStatus.rejected => ('Demande pro refusée', 'Voir le motif et corriger', 'Corriger'),
      ProStatus.none => ('Garage, flotte ou revendeur ?', 'Ouvrez un compte pro : prix par quantité', 'Découvrir'),
    };
    return Material(
      color: AppColors.proSoft,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            Positioned(
              right: -14,
              bottom: -22,
              child: Icon(Icons.handyman_rounded, size: 120, color: AppColors.proDecor),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: AppColors.pro, borderRadius: BorderRadius.circular(8)),
                    child: const Text(
                      'PRO',
                      style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.proInk),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 70),
                    child: Text(subtitle, style: TextStyle(fontSize: 13.5, color: AppColors.pro)),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12)),
                    child: Text(
                      action,
                      style: TextStyle(color: AppColors.pro, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Allô Kickas (service client) : écrire, appeler, WhatsApp.
class _HelpCard extends StatelessWidget {
  const _HelpCard();

  Future<void> _launch(BuildContext context, Uri uri) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) showSnack(context, 'Impossible d\'ouvrir ce lien sur ce téléphone.', error: true);
  }

  @override
  Widget build(BuildContext context) {
    final phone = Env.supportPhone;
    return SoftCard(
      title: 'Allô Kickas',
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(6, 0, 6, 12),
            child: Text(
              'Besoin d\'aide ? Nous cherchons la pièce pour vous, du lundi au samedi.',
              style: TextStyle(fontSize: 13.5, color: AppColors.muted),
            ),
          ),
          Row(
            spacing: 8,
            children: [
              _HelpButton(
                icon: Icons.chat_bubble_outline_rounded,
                label: 'Écrire',
                onTap: () => context.go(Routes.messages),
              ),
              _HelpButton(
                icon: Icons.phone_outlined,
                label: 'Appeler',
                onTap: () => _launch(context, Uri(scheme: 'tel', path: phone)),
              ),
              _HelpButton(
                icon: Icons.forum_outlined,
                label: 'WhatsApp',
                onTap: () => _launch(context, Uri.https('wa.me', phone.replaceAll('+', ''))),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HelpButton extends StatelessWidget {
  const _HelpButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(
              children: [
                Icon(icon, color: AppColors.ink),
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Version extends StatelessWidget {
  const _Version();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: FutureBuilder<PackageInfo>(
        future: PackageInfo.fromPlatform(),
        builder: (context, snap) {
          final info = snap.data;
          return Text(
            info == null
                ? 'Kickas · un produit de DFG Group'
                : 'Kickas · version ${info.version} (${info.buildNumber})\nUn produit de DFG Group',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppColors.muted),
          );
        },
      ),
    );
  }
}
