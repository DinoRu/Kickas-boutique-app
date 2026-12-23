import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/di/injection.dart';
import '../../../core/push/push_registrar.dart';
import '../../auth/presentation/guest.dart';
import 'watch_cubit.dart';

/// Suivre une pièce demande un compte : c'est lui qu'on prévient. Un visiteur se connecte puis
/// retrouve son geste fait, sans avoir à toucher le bouton une deuxième fois.
Future<void> _watch(
  BuildContext context, {
  required bool on,
  required Future<String?> Function(WatchCubit cubit) change,
  required String done,
}) async {
  // Gardés avant la connexion : l'écran est recréé pour le compte connecté.
  final cubit = context.read<WatchCubit>();
  final messenger = ScaffoldMessenger.of(context);
  if (!await ensureSignedIn(context)) return;
  HapticFeedback.lightImpact();
  final error = await change(cubit);
  if (error == null && !on) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(error ?? done),
        backgroundColor: error == null ? AppColors.brand : AppColors.danger,
        behavior: SnackBarBehavior.floating,
        persist: false,
      ),
    );
  // Le bon moment pour demander l'autorisation : le client vient de demander à être prévenu.
  if (error == null) await sl<PushRegistrar>().askAndRegister();
}

Future<void> toggleFavorite(BuildContext context, String productId) {
  final on = !context.read<WatchCubit>().state.favorites.contains(productId);
  return _watch(
    context,
    on: on,
    change: (c) => c.setFavorite(productId, on),
    done: 'Ajouté à vos favoris. Nous vous prévenons si le prix baisse.',
  );
}

Future<void> toggleStockAlert(BuildContext context, String productId) {
  final on = !context.read<WatchCubit>().state.stockAlerts.contains(productId);
  return _watch(
    context,
    on: on,
    change: (c) => c.setStockAlert(productId, on),
    done: 'C\'est noté : nous vous prévenons dès son retour en stock.',
  );
}

/// Cœur rond posé sur une photo.
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key, required this.productId, this.size = 34, this.dark = false});

  final String productId;
  final double size;

  /// Pastille sombre de la fiche produit (sinon claire, sur les cartes).
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final on = context.select((WatchCubit c) => c.state.favorites.contains(productId));
    return Semantics(
      button: true,
      enabled: true,
      toggled: on,
      label: on ? 'Retirer des favoris' : 'Ajouter aux favoris',
      onTap: () => toggleFavorite(context, productId),
      excludeSemantics: true,
      child: Material(
        color: dark ? const Color(0x7317123A) : Colors.white.withValues(alpha: 0.92),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => toggleFavorite(context, productId),
          child: SizedBox.square(
            dimension: size,
            child: Icon(
              on ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              size: size * 0.55,
              color: on ? const Color(0xFFFF4D5E) : (dark ? Colors.white : const Color(0xFF17123A)),
            ),
          ),
        ),
      ),
    );
  }
}

/// « Prévenez-moi » sur une pièce en rupture.
class StockAlertButton extends StatelessWidget {
  const StockAlertButton({super.key, required this.productId});

  final String productId;

  @override
  Widget build(BuildContext context) {
    final on = context.select((WatchCubit c) => c.state.stockAlerts.contains(productId));
    final icon = Icon(on ? Icons.notifications_active_rounded : Icons.notifications_none_rounded, size: 18);
    return on
        ? FilledButton.tonalIcon(
            onPressed: () => toggleStockAlert(context, productId),
            icon: icon,
            label: const Text('Vous serez prévenu · Annuler'),
          )
        : OutlinedButton.icon(
            onPressed: () => toggleStockAlert(context, productId),
            icon: icon,
            label: const Text('Prévenez-moi du retour en stock'),
          );
  }
}
