import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';

/// Carte blanche aux grands arrondis (compte, profil, paramètres).
class SoftCard extends StatelessWidget {
  const SoftCard({super.key, required this.child, this.padding = EdgeInsets.zero, this.title});

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Titre en gras en haut de la carte (« Sécurité », « Application »…).
  final String? title;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 2),
              child: Text(
                title!,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
              ),
            ),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

/// Ligne sobre : titre, sous-titre gris, valeur et chevron ; séparateur fin sous la ligne.
class PlainRow extends StatelessWidget {
  const PlainRow({
    super.key,
    required this.title,
    this.subtitle,
    this.value,
    this.leading,
    this.trailing,
    this.badge,
    this.onTap,
    this.divider = true,
    this._color,
  });

  final String title;
  final String? subtitle;

  /// Valeur courte à droite (« Français », « FCFA »).
  final String? value;
  final Widget? leading;
  final Widget? trailing;
  final int? badge;
  final VoidCallback? onTap;
  final bool divider;
  final Color? _color;
  Color get color => _color ?? AppColors.ink;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 58),
        margin: const EdgeInsets.only(left: 18),
        padding: const EdgeInsets.fromLTRB(0, 12, 14, 12),
        decoration: BoxDecoration(
          border: divider ? Border(bottom: BorderSide(color: AppColors.border)) : null,
        ),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 14)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 16, color: color, fontWeight: FontWeight.w500),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13.5, color: AppColors.muted, height: 1.3),
                      ),
                    ),
                ],
              ),
            ),
            if (badge != null && badge! > 0)
              Container(
                margin: const EdgeInsets.only(left: 8),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(20)),
                child: Text(
                  '${badge!}',
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
                ),
              ),
            if (value != null)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(value!, style: TextStyle(fontSize: 15, color: AppColors.muted)),
              ),
            trailing ??
                (onTap != null
                    ? Padding(
                        padding: EdgeInsets.only(left: 4),
                        child: Icon(Icons.chevron_right_rounded, color: AppColors.faint),
                      )
                    : const SizedBox()),
          ],
        ),
      ),
    );
  }
}
