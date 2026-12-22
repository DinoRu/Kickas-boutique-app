import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../../catalogue/presentation/home/widgets/home_sections.dart';
import '../../domain/entities/shop_video.dart';
import '../bloc/video_feed_cubit.dart';

/// Vidéos sur l'accueil. Rien n'est affiché s'il n'y en a aucune.
class VideoStrip extends StatelessWidget {
  const VideoStrip({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<VideoFeedCubit, VideoFeedState>(
      builder: (context, state) {
        if (state.items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HomeSectionTitle(
              'En vidéo',
              subtitle: 'Conseils et pièces en moins d\'une minute',
              action: 'Tout voir',
              onAction: () => context.push(Routes.videos),
            ),
            SizedBox(
              height: 214,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: state.items.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) => _Tile(video: state.items[i]),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.video});

  final ShopVideo video;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Vidéo : ${video.title}',
      excludeSemantics: true,
      child: Material(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(Routes.video(video.id)),
          child: SizedBox(
            width: 128,
            child: Stack(
              fit: StackFit.expand,
              children: [
                IgnorePointer(child: AppNetworkImage(video.thumbnailUrl)),
                const IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x00000000), Color(0xD9000000)],
                        stops: [.4, 1],
                      ),
                    ),
                  ),
                ),
                const Positioned(
                  top: 8,
                  left: 8,
                  child: CircleAvatar(
                    radius: 14,
                    backgroundColor: AppColors.orange,
                    child: Icon(Icons.play_arrow_rounded, size: 20, color: Colors.white),
                  ),
                ),
                Positioned(
                  left: 10,
                  right: 8,
                  bottom: 10,
                  child: Text(
                    video.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
