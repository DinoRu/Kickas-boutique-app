import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../domain/entities/shop_status.dart';
import '../bloc/statuses_cubit.dart';

/// Bulles rondes en haut de l'accueil. Anneau orange : pas encore vu ; gris : déjà vu.
/// Rien n'est affiché (pas même un espace) quand aucun statut n'est en ligne.
class StatusStrip extends StatelessWidget {
  const StatusStrip({super.key});

  static const _bubble = 68.0;
  static const _width = 80.0;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<StatusesCubit, StatusesState>(
      builder: (context, state) {
        final items = state.items.where((s) => !s.isExpired()).toList();
        if (items.isEmpty) return const SizedBox.shrink();
        return SizedBox(
          height: 14 + _bubble + 6 + MediaQuery.textScalerOf(context).scale(12) * 1.35 * 2,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, i) => _Bubble(status: items[i]),
          ),
        );
      },
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.status});

  final ShopStatus status;

  @override
  Widget build(BuildContext context) {
    final seen = status.seen;
    return Semantics(
      button: true,
      label: 'Statut : ${status.title}${status.isVideo ? ', vidéo' : ''}${seen ? ', déjà vu' : ''}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => context.push(Routes.status(status.id)),
        child: SizedBox(
          width: StatusStrip._width,
          child: Column(
            children: [
              SizedBox.square(
                dimension: StatusStrip._bubble,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: seen ? AppColors.borderStrong : null,
                          gradient: seen
                              ? null
                              : const LinearGradient(
                                  begin: Alignment.topRight,
                                  end: Alignment.bottomLeft,
                                  colors: [Color(0xFFFBBF24), AppColors.orange, Color(0xFFDC2626)],
                                ),
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(seen ? 1.5 : 2.5),
                          child: DecoratedBox(
                            decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.background),
                            child: Padding(
                              padding: const EdgeInsets.all(2.5),
                              child: ClipOval(child: AppNetworkImage(status.thumbnailUrl)),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (status.isVideo)
                      Positioned(
                        right: -1,
                        bottom: -1,
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.orange,
                            border: Border.all(color: AppColors.background, width: 2),
                          ),
                          child: const Icon(Icons.play_arrow_rounded, size: 14, color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                status.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.25,
                  fontWeight: seen ? FontWeight.w500 : FontWeight.w700,
                  color: seen ? AppColors.muted : AppColors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
