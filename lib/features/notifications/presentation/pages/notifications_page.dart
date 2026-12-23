import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/bloc/load_status.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../domain/entities/app_notification.dart';
import '../bloc/notification_badge_cubit.dart';
import '../bloc/notifications_cubit.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final badge = context.read<NotificationBadgeCubit>();
    return BlocProvider(
      create: (_) => NotificationsCubit(sl(), onUnreadChanged: badge.set)..load(),
      child: const _NotificationsView(),
    );
  }
}

class _NotificationsView extends StatelessWidget {
  const _NotificationsView();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<NotificationsCubit, NotificationsState>(
      listenWhen: (a, b) => b.error != null && b.status.isSuccess,
      listener: (context, state) => showSnack(context, state.error!, error: true),
      builder: (context, state) {
        final cubit = context.read<NotificationsCubit>();
        return Scaffold(
          appBar: AppBar(
            title: const Text('Notifications'),
            actions: [if (state.unread > 0) TextButton(onPressed: cubit.markAllRead, child: const Text('Tout lire'))],
          ),
          body: switch (state.status) {
            LoadStatus.failure when state.items.isEmpty => ErrorView(message: state.error ?? '', onRetry: cubit.load),
            LoadStatus.success when state.items.isEmpty => const EmptyView(
              icon: Icons.notifications_none,
              title: 'Aucune notification',
              message:
                  'Suivi de commande, réponses du vendeur, retours en stock et baisses de prix s\'afficheront ici.',
            ),
            LoadStatus.initial || LoadStatus.loading when state.items.isEmpty => const LoadingView(),
            _ => RefreshIndicator(
              onRefresh: cubit.load,
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (n.metrics.extentAfter < 400) cubit.loadMore();
                  return false;
                },
                child: ListView.separated(
                  itemCount: state.items.length + (state.hasMore ? 1 : 0),
                  separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
                  itemBuilder: (context, i) {
                    if (i >= state.items.length) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    final n = state.items[i];
                    return _NotificationTile(
                      notification: n,
                      onTap: () {
                        cubit.open(n);
                        final route = n.route;
                        if (route == null || !route.startsWith('/boutique')) return;
                        // Onglet (ex. Messages) : on y bascule ; autre écran (commande) : par-dessus.
                        Routes.isTab(route) ? context.go(route) : context.push(route);
                      },
                    );
                  },
                ),
              ),
            ),
          },
        );
      },
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final (icon, color, bg) = switch (n.kind) {
      NotificationKind.message => (Icons.chat_bubble_outline, AppColors.inkSoft, AppColors.proSoft),
      NotificationKind.payment => (Icons.check_circle_outline, AppColors.green, AppColors.greenSoft),
      NotificationKind.restock => (Icons.inventory_2_outlined, AppColors.green, AppColors.greenSoft),
      NotificationKind.priceDrop => (Icons.sell_outlined, AppColors.orangeDark, AppColors.orangeSoft),
      NotificationKind.orderStatus => (Icons.local_shipping_outlined, AppColors.orangeDark, AppColors.orangeSoft),
    };
    return Material(
      color: n.isRead ? AppColors.surface : AppColors.orangeSoft,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            n.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: n.isRead ? FontWeight.w600 : FontWeight.w800),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(Fmt.shortWhen(n.createdAt), style: TextStyle(fontSize: 12, color: AppColors.muted)),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      n.body,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.muted, height: 1.35),
                    ),
                  ],
                ),
              ),
              if (!n.isRead)
                Container(
                  margin: const EdgeInsets.only(left: 8, top: 6),
                  width: 9,
                  height: 9,
                  decoration: const BoxDecoration(color: AppColors.orange, shape: BoxShape.circle),
                  child: Semantics(label: 'Non lue'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Raccourci pour la cloche de l'accueil.
void openNotifications(BuildContext context) => context.push(Routes.notifications);
