import 'package:material_ui/material_ui.dart';

import '../../../../../app/theme/app_colors.dart';

/// Squelette affiché pendant le chargement : la mise en page ne « saute » pas.
class ProductSkeleton extends StatefulWidget {
  const ProductSkeleton({super.key});

  @override
  State<ProductSkeleton> createState() => _ProductSkeletonState();
}

class _ProductSkeletonState extends State<ProductSkeleton> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h) => Container(
      width: w,
      height: h,
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(6)),
    );
    return Semantics(
      label: 'Chargement de la fiche',
      child: FadeTransition(
        opacity: Tween(begin: 0.45, end: 1.0).animate(_pulse),
        child: Container(
          color: AppColors.surface,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              bar(90, 22),
              bar(160, 30),
              bar(220, 14),
              const SizedBox(height: 14),
              bar(double.infinity, 48),
              bar(double.infinity, 120),
            ],
          ),
        ),
      ),
    );
  }
}
