import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/order.dart';

/// Opérateur Mobile Money : nom, couleur et logo (fournis par Kickas).
(String, Color, String) operatorBrand(String? operator) => switch (operator) {
  'orange' => ('Orange Money', const Color(0xFFFF7900), 'assets/payments/orange_money.png'),
  _ => ('Wave', const Color(0xFF1DC8F2), 'assets/payments/wave.png'),
};

/// Paiement en mode test (serveur sans agrégateur) : tout se passe dans l'application.
/// Renvoie `success`, `failure` ou `cancel` (ou `null` si la feuille est fermée).
Future<String?> showTestPaymentSheet(BuildContext context, {required Order order}) {
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    isScrollControlled: true,
    builder: (sheet) => _TestPaymentSheet(order: order),
  );
}

class _TestPaymentSheet extends StatelessWidget {
  const _TestPaymentSheet({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final (name, color, asset) = operatorBrand(order.paymentOperator);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(18)),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  asset,
                  width: 44,
                  height: 44,
                  errorBuilder: (_, _, _) => Icon(Icons.account_balance_wallet_outlined, color: color, size: 30),
                ),
              ),
            ).centered,
            Text(
              'Payer avec $name',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              Fmt.price(order.totalTtc),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.5),
            ),
            Text(
              'Commande ${order.orderNumber}',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.orangeSoft, borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: [
                  Icon(Icons.science_outlined, size: 18, color: AppColors.orangeDark),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Mode test : aucune somme n\'est débitée. En production, le paiement passe par $_provider.',
                      style: TextStyle(fontSize: 13, color: AppColors.orangeDark, height: 1.3),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: () => Navigator.pop(context, 'success'),
              child: const Text('Confirmer le paiement'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: () => Navigator.pop(context, 'failure'),
              child: const Text('Simuler un échec'),
            ),
            TextButton(onPressed: () => Navigator.pop(context, 'cancel'), child: const Text('Annuler')),
          ],
        ),
      ),
    );
  }
}

const _provider = 'l\'agrégateur Mobile Money';

extension on Widget {
  Widget get centered => Center(child: this);
}
