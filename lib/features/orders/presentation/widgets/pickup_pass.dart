import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/qr_matrix.dart';
import '../../domain/entities/order.dart';

/// Pass de retrait : QR code à scanner au comptoir, et le code à 6 caractères en secours.
class PickupPass extends StatelessWidget {
  const PickupPass({super.key, required this.order, this.qrSize = 196});

  final Order order;
  final double qrSize;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final qr = o.pickupQr;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.orangeBorder, width: 1.5),
      ),
      child: Column(
        children: [
          Text(
            'Votre commande vous attend',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.ink),
          ),
          const SizedBox(height: 2),
          Text(
            'Montrez ce QR code au comptoir${o.pickupPointName != null ? ' · ${o.pickupPointName}' : ''}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          const SizedBox(height: 14),
          if (qr != null)
            GestureDetector(
              onTap: () => showPickupPassFullScreen(context, o),
              child: QrMatrix(
                modules: qr.modules,
                size: qrSize,
                semanticLabel: 'QR code de retrait de la commande ${o.orderNumber}',
              ),
            ),
          const SizedBox(height: 10),
          Text('ou donnez le code', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
          GestureDetector(
            onLongPress: () {
              Clipboard.setData(ClipboardData(text: o.pickupCode!));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Code copié.')));
            },
            child: Text(
              o.pickupCode!,
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w900,
                letterSpacing: 6,
                color: AppColors.ink,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (o.pickupDeadline != null)
            Text(
              'À retirer avant le ${Fmt.dateTime(o.pickupDeadline)}',
              style: TextStyle(fontSize: 12.5, color: AppColors.orangeDark, fontWeight: FontWeight.w600),
            ),
          if (qr != null) ...[
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: () => showPickupPassFullScreen(context, o),
              icon: const Icon(Icons.fullscreen_rounded),
              label: const Text('Afficher en grand'),
            ),
          ],
        ],
      ),
    );
  }
}

/// QR code en plein écran, sur fond blanc : plus facile à scanner au comptoir.
Future<void> showPickupPassFullScreen(BuildContext context, Order order) {
  final qr = order.pickupQr;
  if (qr == null) return Future.value();
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (context) => Scaffold(
        backgroundColor: AppColors.surface,
        appBar: AppBar(backgroundColor: AppColors.surface, title: Text('Retrait · ${order.orderNumber}')),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LayoutBuilder(
                    builder: (context, c) => QrMatrix(
                      modules: qr.modules,
                      size: c.maxWidth.clamp(0, 340).toDouble(),
                      semanticLabel: 'QR code de retrait de la commande ${order.orderNumber}',
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    order.pickupCode ?? '',
                    style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 8),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    order.pickupPointName ?? 'Point de retrait',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Montez la luminosité de l\'écran si le scan ne passe pas.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
