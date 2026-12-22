import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import 'app_network_image.dart';

/// Logos livrés avec l'application (mêmes fichiers que le site : public/brands).
const _bundledLogos = {
  'baic',
  'brilliance',
  'byd',
  'changan',
  'chery',
  'dfsk',
  'dongfeng',
  'exeed',
  'faw',
  'forthing',
  'foton',
  'gac',
  'geely',
  'great-wall',
  'haval',
  'hongqi',
  'hyundai',
  'jac',
  'jaecoo',
  'jetour',
  'jmc',
  'kaiyi',
  'lifan',
  'maxus',
  'mg',
  'omoda',
  'shacman',
  'sinotruk',
  'suzuki',
  'toyota',
  'wuling',
};

/// Marques qui utilisent le logo d'une autre (mêmes correspondances que le site).
const _logoAliases = {
  'bestune': 'faw', // Bestune est une marque du groupe FAW
  'livan': 'lifan', // Lifan est devenu Livan
};

/// Fichier de logo intégré d'une marque, ou null.
String? _bundledLogo(String name) {
  final slug = brandSlug(name);
  final file = _logoAliases[slug] ?? slug;
  return _bundledLogos.contains(file) ? file : null;
}

String brandSlug(String name) => name.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');

/// Logo d'une marque automobile : logo de l'API, sinon logo intégré, sinon le nom.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, required this.name, this.logoUrl, this.size = 40, this._color});

  final String name;
  final String? logoUrl;
  final double size;
  final Color? _color;
  Color get color => _color ?? AppColors.ink;

  static bool hasLogo(String name, {String? logoUrl}) => logoUrl != null || _bundledLogo(name) != null;

  @override
  Widget build(BuildContext context) {
    final logo = _bundledLogo(name);
    final Widget child;
    if (logoUrl != null) {
      child = AppNetworkImage(logoUrl, fit: BoxFit.contain);
    } else if (logo != null) {
      child = SvgPicture.asset(
        'assets/brands/$logo.svg',
        fit: BoxFit.contain,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
        semanticsLabel: name,
      );
    } else {
      // Pas de logo : le nom en capitales, ajusté à la place disponible.
      child = FittedBox(
        child: Text(
          name.toUpperCase(),
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.5, color: color),
        ),
      );
    }
    return SizedBox.square(
      dimension: size,
      child: Center(child: child),
    );
  }
}

/// « GREAT WALL » → « Great Wall » (sigles courts gardés : BYD, MG, JAC).
String brandDisplayName(String name) =>
    name.split(' ').map((w) => w.length <= 3 ? w : w[0] + w.substring(1).toLowerCase()).join(' ');
