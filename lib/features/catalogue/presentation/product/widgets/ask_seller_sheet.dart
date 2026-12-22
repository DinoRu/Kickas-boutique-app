import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../auth/presentation/guest.dart';
import '../../../../../app/router/routes.dart';
import '../../../../../app/theme/app_colors.dart';
import '../../../../../core/di/injection.dart';
import '../../../../../shared/widgets/state_views.dart';
import '../bloc/ask_seller_cubit.dart';

/// Feuille « Poser une question » : le message part avec la fiche de la pièce.
/// [urgent] : pièce en rupture, le client demande à l'équipe une commande rapide.
Future<void> showAskSellerSheet(
  BuildContext context, {
  required String productId,
  required String productName,
  bool urgent = false,
}) async {
  // La connexion peut recréer l'écran appelant : la feuille s'ouvre depuis le navigateur racine.
  final navigator = Navigator.of(context, rootNavigator: true);
  if (!await ensureSignedIn(context) || !navigator.mounted) return;
  return showModalBottomSheet<void>(
    context: navigator.context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => BlocProvider(
      create: (_) => AskSellerCubit(sl(), productId),
      child: _AskSellerSheet(productName: productName, urgent: urgent),
    ),
  );
}

class _AskSellerSheet extends StatefulWidget {
  const _AskSellerSheet({required this.productName, this.urgent = false});

  final String productName;
  final bool urgent;

  @override
  State<_AskSellerSheet> createState() => _AskSellerSheetState();
}

class _AskSellerSheetState extends State<_AskSellerSheet> {
  final _text = TextEditingController();
  static const _suggestions = [
    'Est-ce compatible avec mon véhicule ?',
    'Quel est le délai de livraison ?',
    'Avez-vous la pièce d\'origine ?',
  ];
  static const _urgentSuggestions = [
    'J\'en ai besoin aujourd\'hui, est-ce possible ?',
    'Quel est le délai le plus court ?',
    'Avez-vous une pièce équivalente en stock ?',
  ];

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AskSellerCubit, AskSellerState>(
      listener: (context, state) {
        if (state.sent) {
          final messenger = ScaffoldMessenger.of(context);
          final router = GoRouter.of(context);
          Navigator.of(context).pop();
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                widget.urgent
                    ? 'Demande envoyée à l\'équipe. Réponse dans Messages.'
                    : 'Question envoyée. Réponse dans Messages.',
              ),
              behavior: SnackBarBehavior.floating,
              persist: false,
              action: SnackBarAction(label: 'Ouvrir', onPressed: () => router.go(Routes.messages)),
            ),
          );
        }
        if (state.error != null) showSnack(context, state.error!, error: true);
      },
      builder: (context, state) {
        return Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.urgent ? 'Commande urgente' : 'Une question sur cette pièce ?',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              if (widget.urgent) ...[
                const SizedBox(height: 4),
                const Text(
                  'Cette pièce est en rupture. Dites-nous pour quand il vous la faut : '
                  'l\'équipe cherche la solution la plus rapide et vous répond dans Messages.',
                  style: TextStyle(fontSize: 13, height: 1.35),
                ),
              ],
              const SizedBox(height: 4),
              Text(
                widget.productName,
                style: TextStyle(color: AppColors.muted),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final s in widget.urgent ? _urgentSuggestions : _suggestions)
                    ActionChip(label: Text(s), onPressed: () => _text.text = s),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _text,
                autofocus: true,
                minLines: 2,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: widget.urgent
                      ? 'Pour quand ? Quantité, véhicule, lieu de livraison…'
                      : 'Votre question (marque et année du véhicule, n° de châssis…)',
                ),
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder(
                valueListenable: _text,
                builder: (context, value, _) => FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.green),
                  onPressed: state.sending || value.text.trim().isEmpty
                      ? null
                      : () => context.read<AskSellerCubit>().send(_text.text),
                  child: Text(
                    state.sending ? 'Envoi…' : (widget.urgent ? 'Envoyer à l\'équipe' : 'Envoyer au vendeur'),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
