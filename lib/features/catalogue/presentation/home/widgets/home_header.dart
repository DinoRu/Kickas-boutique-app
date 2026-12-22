import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/theme/app_colors.dart';
import '../../../../location/presentation/bloc/location_cubit.dart';
import '../../../../location/presentation/widgets/location_sheet.dart';
import '../../../../notifications/presentation/bloc/notification_badge_cubit.dart';

/// En-tête de l'accueil.
///
/// Déplié : lieu de livraison et cloche sous la barre d'état, puis la barre de recherche.
/// Au défilement, la rangée du haut remonte en s'effaçant et seule la barre de recherche
/// reste épinglée sous la barre d'état.
///
/// En-tête dessiné par un [SliverPersistentHeaderDelegate] : chaque élément a une position
/// calculée (un SliverAppBar repositionne lui-même son contenu, ce qui décalait la rangée).
class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key, required this.onSearch, required this.onFilters, required this.onNotifications});

  final VoidCallback onSearch;

  /// Icône de réglages de la barre : ouvre les filtres (pas la recherche texte).
  final VoidCallback onFilters;
  final VoidCallback onNotifications;

  /// Barre de recherche (champ de 48 + marges).
  static const searchBarHeight = 68.0;

  /// Rangée « Livrer à » + cloche : deux lignes de texte qui suivent la taille de police.
  static double topRowHeight(BuildContext context) => 18 + MediaQuery.textScalerOf(context).scale(40);

  @override
  Widget build(BuildContext context) {
    final statusBar = MediaQuery.paddingOf(context).top;
    return SliverPersistentHeader(
      pinned: true,
      delegate: _HeaderDelegate(
        statusBar: statusBar,
        topRow: topRowHeight(context),
        onSearch: onSearch,
        onFilters: onFilters,
        onNotifications: onNotifications,
      ),
    );
  }
}

class _HeaderDelegate extends SliverPersistentHeaderDelegate {
  _HeaderDelegate({
    required this.statusBar,
    required this.topRow,
    required this.onSearch,
    required this.onFilters,
    required this.onNotifications,
  });

  final double statusBar;
  final double topRow;
  final VoidCallback onSearch;
  final VoidCallback onFilters;
  final VoidCallback onNotifications;

  @override
  double get maxExtent => statusBar + topRow + HomeHeader.searchBarHeight;

  @override
  double get minExtent => statusBar + HomeHeader.searchBarHeight;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final range = maxExtent - minExtent;
    final shrink = shrinkOffset.clamp(0.0, range);
    // 0 = déplié, 1 = seule la recherche reste.
    final t = range <= 0 ? 1.0 : shrink / range;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: AppColors.brand,
        elevation: t >= 1 ? 3 : 0,
        shadowColor: const Color(0x4017123A),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(bottom: Radius.circular(22))),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Rangée du haut : remonte avec le défilement et s'efface.
            Positioned(
              left: 16,
              right: 8,
              top: statusBar - shrink,
              height: topRow,
              child: IgnorePointer(
                ignoring: t > 0.5,
                child: Opacity(
                  opacity: (1 - t * 1.4).clamp(0.0, 1.0),
                  child: Row(
                    children: [
                      const Expanded(child: _LocationButton()),
                      _Bell(onTap: onNotifications),
                    ],
                  ),
                ),
              ),
            ),
            // Barre de recherche : toujours en bas de l'en-tête.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: HomeHeader.searchBarHeight,
              child: _SearchBar(onTap: onSearch, onFilters: onFilters),
            ),
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_HeaderDelegate old) =>
      old.statusBar != statusBar ||
      old.topRow != topRow ||
      old.onSearch != onSearch ||
      old.onFilters != onFilters ||
      old.onNotifications != onNotifications;
}

class _LocationButton extends StatelessWidget {
  const _LocationButton();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LocationCubit>().state;
    final label = s.location?.label ?? (s.ready ? 'Choisir ma commune' : '…');
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        button: true,
        label: 'Lieu de livraison : $label. Modifier',
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => showLocationSheet(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
            child: ExcludeSemantics(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.location_on, color: AppColors.orange, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Livrer à', style: TextStyle(color: AppColors.borderStrong, fontSize: 11.5)),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
                              ),
                            ),
                            const Icon(Icons.keyboard_arrow_down, color: Colors.white, size: 20),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Bell extends StatelessWidget {
  const _Bell({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final unread = context.watch<NotificationBadgeCubit>().state;
    return IconButton(
      tooltip: unread > 0 ? 'Notifications, $unread non lues' : 'Notifications',
      onPressed: onTap,
      style: IconButton.styleFrom(
        backgroundColor: Colors.white.withValues(alpha: 0.1),
        fixedSize: const Size(46, 46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: Badge.count(
        count: unread,
        isLabelVisible: unread > 0,
        backgroundColor: AppColors.orange,
        child: const Icon(Icons.notifications_none_rounded, color: Colors.white),
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.onTap, required this.onFilters});

  final VoidCallback onTap;
  final VoidCallback onFilters;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          height: 48,
          child: Row(
            children: [
              // Zone texte : ouvre la recherche.
              Expanded(
                child: Semantics(
                  button: true,
                  label: 'Rechercher une pièce',
                  child: InkWell(
                    onTap: onTap,
                    child: ExcludeSemantics(
                      child: Row(
                        children: [
                          SizedBox(width: 14),
                          Icon(Icons.search, color: AppColors.muted),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Pièce, référence, 5W-40…',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: AppColors.muted, fontSize: 15),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // Bouton orange : ouvre les filtres.
              Padding(
                padding: const EdgeInsets.all(5),
                child: Material(
                  color: AppColors.orange,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: onFilters,
                    child: Semantics(
                      button: true,
                      label: 'Filtrer les pièces',
                      child: const SizedBox(
                        width: 38,
                        height: 38,
                        child: Icon(Icons.tune, color: Colors.white, size: 20),
                      ),
                    ),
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
