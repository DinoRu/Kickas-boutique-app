import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/router/routes.dart';
import '../../../../../app/theme/app_colors.dart';
import '../../../../../shared/widgets/app_network_image.dart';
import '../../../../cart/presentation/bloc/cart_bloc.dart';
import '../../../../watch/presentation/watch_buttons.dart';
import 'photo_viewer_page.dart';

/// Hauteur de la rangée d'onglets sous la barre repliée.
const productTabsHeight = 46.0;

/// En-tête de la fiche : la photo remplit tout le haut de l'écran, barre d'état comprise,
/// avec le compteur « Photos 1/6 ». Au défilement, elle se replie en barre blanche :
/// retour, champ de recherche, panier, puis les onglets de la fiche (Aperçu, Détails…).
class ProductHeader extends StatelessWidget {
  const ProductHeader({
    super.key,
    required this.productId,
    required this.photos,
    required this.title,
    this.searchHint,
    this.onShare,
    this.tabs = const [],
    this.tabIndex = 0,
    this.onTab,
  });

  final String productId;

  /// URL des photos.
  final List<String?> photos;

  /// Nom de la pièce, lu par les lecteurs d'écran sur la photo.
  final String title;

  /// Texte du champ de recherche de la barre repliée.
  final String? searchHint;
  final void Function(Rect origin)? onShare;
  final List<String> tabs;
  final int tabIndex;
  final ValueChanged<int>? onTab;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    // Photo carrée, plafonnée sur tablette.
    final expanded = math.min(width, 460.0);
    return SliverAppBar(
      pinned: true,
      stretch: true,
      expandedHeight: expanded,
      collapsedHeight: kToolbarHeight + (tabs.isEmpty ? 0 : productTabsHeight),
      automaticallyImplyLeading: false,
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
      flexibleSpace: _HeaderContent(
        productId: productId,
        photos: photos,
        title: title,
        searchHint: searchHint,
        onShare: onShare,
        tabs: tabs,
        tabIndex: tabIndex,
        onTab: onTab,
      ),
    );
  }
}

class _HeaderContent extends StatefulWidget {
  const _HeaderContent({
    required this.productId,
    required this.photos,
    required this.title,
    this.searchHint,
    this.onShare,
    required this.tabs,
    required this.tabIndex,
    this.onTab,
  });

  final String productId;
  final List<String?> photos;
  final String title;
  final String? searchHint;
  final void Function(Rect origin)? onShare;
  final List<String> tabs;
  final int tabIndex;
  final ValueChanged<int>? onTab;

  @override
  State<_HeaderContent> createState() => _HeaderContentState();
}

class _HeaderContentState extends State<_HeaderContent> {
  final _page = PageController();
  int _index = 0;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _openViewer() {
    Navigator.of(context, rootNavigator: true).push(
      // Sans animation : le plein écran s'ouvre et se ferme d'un coup.
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) =>
            PhotoViewerPage(photos: widget.photos, initialIndex: _index, onIndexChanged: (i) => _page.jumpToPage(i)),
      ),
    );
  }

  void _back() => context.canPop() ? context.pop() : context.go(Routes.home);

  void _search() => context.push(Routes.search);

  @override
  Widget build(BuildContext context) {
    final settings = context.dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>()!;
    final top = MediaQuery.paddingOf(context).top;
    final range = settings.maxExtent - settings.minExtent;
    // 0 = déplié (photo entière), 1 = replié (barre blanche).
    final t = range <= 0 ? 1.0 : ((settings.maxExtent - settings.currentExtent) / range).clamp(0.0, 1.0);
    final barOpacity = ((t - 0.6) / 0.3).clamp(0.0, 1.0);
    final overlayOpacity = (1 - t * 1.8).clamp(0.0, 1.0);
    final photos = widget.photos.isEmpty ? <String?>[null] : widget.photos;
    final collapsed = barOpacity > 0.5;
    final buttonsTop = top + (kToolbarHeight - 40) / 2;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Photos : elles remplissent tout l'en-tête, jusque sous la barre d'état et les boutons.
        Semantics(
          label: 'Photos de ${widget.title}',
          button: true,
          child: GestureDetector(
            onTap: _openViewer,
            child: ColoredBox(
              color: AppColors.surfaceAlt,
              child: PageView.builder(
                controller: _page,
                itemCount: photos.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (_, i) =>
                    AppNetworkImage(photos[i], fit: BoxFit.cover, placeholderIcon: Icons.settings_outlined),
              ),
            ),
          ),
        ),
        // Compteur de photos, en bas à gauche.
        Positioned(
          left: 14,
          bottom: 12,
          child: IgnorePointer(
            child: Opacity(
              opacity: overlayOpacity,
              child: _Pill(photos.length > 1 ? 'Photos ${_index + 1}/${photos.length}' : 'Photo'),
            ),
          ),
        ),
        // Boutons sur la photo : pastilles sombres translucides.
        Positioned(
          left: 12,
          right: 12,
          top: buttonsTop,
          child: IgnorePointer(
            ignoring: collapsed,
            child: Opacity(
              opacity: 1 - barOpacity,
              child: Row(
                children: [
                  _RoundButton(icon: Icons.arrow_back_ios_new_rounded, tooltip: 'Retour', onTap: _back),
                  const Spacer(),
                  _RoundButton(icon: Icons.search_rounded, tooltip: 'Rechercher', onTap: _search),
                  const SizedBox(width: 8),
                  Builder(
                    builder: (btnContext) => _RoundButton(
                      icon: Icons.ios_share_rounded,
                      tooltip: 'Partager',
                      onTap: widget.onShare == null
                          ? null
                          : () {
                              final box = btnContext.findRenderObject()! as RenderBox;
                              widget.onShare!(box.localToGlobal(Offset.zero) & box.size);
                            },
                    ),
                  ),
                  const SizedBox(width: 8),
                  FavoriteButton(productId: widget.productId, size: 40, dark: true),
                  const SizedBox(width: 8),
                  const _CartButton(round: true),
                ],
              ),
            ),
          ),
        ),
        // Barre repliée : retour, recherche, panier, puis les onglets.
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: top + kToolbarHeight + (widget.tabs.isEmpty ? 0 : productTabsHeight),
          child: IgnorePointer(
            ignoring: !collapsed,
            child: Opacity(
              opacity: barOpacity,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  border: Border(bottom: BorderSide(color: AppColors.border)),
                ),
                child: Padding(
                  padding: EdgeInsets.only(top: top),
                  child: Column(
                    children: [
                      SizedBox(
                        height: kToolbarHeight,
                        child: Row(
                          children: [
                            IconButton(
                              tooltip: 'Retour',
                              onPressed: _back,
                              icon: Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: AppColors.ink),
                            ),
                            Expanded(
                              child: _SearchPill(hint: widget.searchHint, onTap: _search),
                            ),
                            const SizedBox(width: 4),
                            const _CartButton(round: false),
                            const SizedBox(width: 6),
                          ],
                        ),
                      ),
                      if (widget.tabs.isNotEmpty)
                        SizedBox(
                          height: productTabsHeight,
                          child: _Tabs(tabs: widget.tabs, index: widget.tabIndex, onTap: widget.onTab),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Pastille ronde sombre et translucide, posée sur la photo.
class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.tooltip, this.onTap, this.badge = 0});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: const Color(0x7317123A),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          // Center : sans lui, le badge colle l'icône en haut à gauche de la pastille.
          child: SizedBox.square(
            dimension: 40,
            child: Center(
              child: Badge.count(
                count: badge,
                isLabelVisible: badge > 0,
                backgroundColor: AppColors.orange,
                offset: const Offset(9, -9),
                child: Icon(icon, color: Colors.white, size: 20),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Champ de recherche de la barre repliée : ouvre la recherche principale.
class _SearchPill extends StatelessWidget {
  const _SearchPill({this.hint, required this.onTap});

  final String? hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Rechercher une pièce',
      excludeSemantics: true,
      child: Material(
        color: AppColors.surface,
        shape: StadiumBorder(side: BorderSide(color: AppColors.ink, width: 1.4)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: SizedBox(
            height: 40,
            child: Row(
              children: [
                const SizedBox(width: 14),
                Icon(Icons.search_rounded, size: 20, color: AppColors.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    hint ?? 'Rechercher une pièce',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, color: AppColors.ink),
                  ),
                ),
                const SizedBox(width: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Onglets de la fiche : l'onglet actif est souligné en orange ; toucher fait défiler.
class _Tabs extends StatelessWidget {
  const _Tabs({required this.tabs, required this.index, this.onTap});

  final List<String> tabs;
  final int index;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < tabs.length; i++)
          // Largeur selon la longueur du libellé : « Recommandé » tient sans être coupé.
          Expanded(
            flex: tabs[i].length + 5,
            child: Semantics(
              button: true,
              selected: i == index,
              child: InkWell(
                onTap: onTap == null ? null : () => onTap!(i),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        tabs[i],
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: i == index ? FontWeight.w800 : FontWeight.w500,
                          color: i == index ? AppColors.ink : AppColors.muted,
                        ),
                      ),
                    ),
                    const SizedBox(height: 9),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      height: 3,
                      width: i == index ? 44 : 0,
                      decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(2)),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _CartButton extends StatelessWidget {
  const _CartButton({required this.round});

  /// Pastille sombre sur la photo, ou simple icône dans la barre blanche.
  final bool round;

  @override
  Widget build(BuildContext context) {
    final count = context.select((CartBloc b) => b.state.count);
    final tooltip = count > 0 ? 'Panier, $count article${count > 1 ? 's' : ''}' : 'Panier';
    void open() => context.go(Routes.cart);
    if (round) {
      return _RoundButton(icon: Icons.shopping_cart_outlined, tooltip: tooltip, badge: count, onTap: open);
    }
    return IconButton(
      tooltip: tooltip,
      onPressed: open,
      icon: Badge.count(
        count: count,
        isLabelVisible: count > 0,
        backgroundColor: AppColors.orange,
        child: Icon(Icons.shopping_cart_outlined, color: AppColors.ink),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: const Color(0x8C17123A), borderRadius: BorderRadius.circular(16)),
      child: Text(
        text,
        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );
  }
}
