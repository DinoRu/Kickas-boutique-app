import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';

class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.pro = false, this.dark = false, this.size = 20});

  final bool pro;

  /// Sur fond clair : « Kick » en encre au lieu de blanc.
  final bool dark;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
          TextSpan(
            text: 'Kick',
            style: TextStyle(
              color: dark ? AppColors.ink : Colors.white,
              fontSize: size,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
            children: [
              const TextSpan(
                text: 'as',
                style: TextStyle(color: AppColors.orange),
              ),
            ],
          ),
        ),
        if (pro) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(color: AppColors.pro, borderRadius: BorderRadius.circular(6)),
            child: const Text(
              'PRO',
              style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.6),
            ),
          ),
        ],
      ],
    );
  }
}
