import 'package:material_ui/material_ui.dart';

/// Prix au bout d'une ligne : toujours entier, il rétrécit plutôt que de déborder ou d'être coupé
/// (petit téléphone, grands caractères, gros montant).
class PriceText extends StatelessWidget {
  const PriceText(this.price, {super.key, this.style, this.maxShare = 0.5});

  final String price;
  final TextStyle? style;

  /// Part maximale de la largeur de l'écran.
  final double maxShare;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * maxShare),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Text(price, maxLines: 1, style: style),
    ),
  );
}
