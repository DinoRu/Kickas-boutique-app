import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../shared/widgets/badge_chip.dart';
import '../../domain/entities/order.dart';

class OrderStatusChip extends StatelessWidget {
  const OrderStatusChip({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final color = switch (order.status) {
      OrderStatus.delivered => AppColors.green,
      OrderStatus.cancelled => AppColors.danger,
      OrderStatus.offered => AppColors.pro,
      OrderStatus.pending => AppColors.orangeDark,
      _ => AppColors.inkSoft,
    };
    return BadgeChip(order.statusLabel, color: color);
  }
}
