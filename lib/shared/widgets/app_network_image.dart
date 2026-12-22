import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../core/config/env.dart';

/// Image de l'API (URL relative ou absolue), mise en cache sur le téléphone.
class AppNetworkImage extends StatelessWidget {
  const AppNetworkImage(this.url, {super.key, this.fit = BoxFit.cover, this.placeholderIcon = Icons.image_outlined});

  final String? url;
  final BoxFit fit;
  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    final resolved = Env.resolveUrl(url);
    final placeholder = ColoredBox(
      color: AppColors.surfaceAlt,
      child: Center(child: Icon(placeholderIcon, color: AppColors.muted)),
    );
    if (resolved == null) return placeholder;
    return CachedNetworkImage(
      imageUrl: resolved,
      fit: fit,
      placeholder: (_, _) => placeholder,
      errorWidget: (_, _, _) => placeholder,
    );
  }
}
