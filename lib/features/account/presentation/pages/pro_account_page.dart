import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../domain/entities/pro_account.dart';
import '../../domain/entities/profile.dart';
import '../bloc/pro_account_cubit.dart';

/// Statut du compte pro et pièces du dossier de vérification.
/// L'envoi du dossier (carte, photos) sera la prochaine étape du parcours.
class ProAccountPage extends StatelessWidget {
  const ProAccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProAccountCubit(sl())..load(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Compte pro')),
        body: BlocBuilder<ProAccountCubit, ProAccountState>(
          builder: (context, state) {
            if (state.status.isFailure) {
              return ErrorView(message: state.error ?? '', onRetry: context.read<ProAccountCubit>().load);
            }
            final pro = state.pro;
            if (pro == null) return const LoadingView();
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _StatusCard(pro: pro),
                const SizedBox(height: 16),
                const Text('Dossier de vérification', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  'Documents privés, vus uniquement par l\'équipe Kickas pour vérifier votre activité.',
                  style: TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 10),
                _Check(
                  done: pro.verification.location,
                  label: 'Emplacement du local sur la carte',
                  detail: pro.address,
                ),
                _Check(done: pro.verification.idCards > 0, label: "Pièce d'identité du gérant"),
                _Check(
                  done: pro.verification.premisesPhotos > 0,
                  label: "Photos de l'atelier ou de la flotte",
                  detail: pro.verification.premisesPhotos > 0 ? '${pro.verification.premisesPhotos} photo(s)' : null,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.pro});

  final ProAccount pro;

  @override
  Widget build(BuildContext context) {
    final (icon, color, text) = switch (pro.status) {
      ProStatus.approved => (
        Icons.verified,
        AppColors.green,
        'Vos prix pro par quantité sont appliqués sur les fiches et dans le panier.',
      ),
      ProStatus.pending => (
        Icons.hourglass_top,
        AppColors.orangeDark,
        'Notre équipe contrôle votre dossier${pro.requestedAt != null ? ' (envoyé le ${Fmt.date(pro.requestedAt)})' : ''}. Réponse sous 48 h ouvrées dans Messages.',
      ),
      ProStatus.rejected => (Icons.error_outline, AppColors.danger, pro.adminNote ?? 'Demande refusée.'),
      ProStatus.none => (
        Icons.storefront_outlined,
        AppColors.pro,
        'Garages, flottes VTC / taxi et entreprises : prix dégressifs par quantité après vérification de votre activité.',
      ),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pro.status.label,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: color),
                  ),
                  if (pro.company != null)
                    Text(
                      '${pro.typeLabel ?? ''} · ${pro.company}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  const SizedBox(height: 6),
                  Text(text, style: const TextStyle(height: 1.4)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Check extends StatelessWidget {
  const _Check({required this.done, required this.label, this.detail});

  final bool done;
  final String label;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        done ? Icons.check_circle : Icons.radio_button_unchecked,
        color: done ? AppColors.green : AppColors.muted,
      ),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: detail != null ? Text(detail!) : null,
    );
  }
}
