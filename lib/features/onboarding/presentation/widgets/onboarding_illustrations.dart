import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../shared/widgets/brand_mark.dart';

// Illustrations de la présentation, dessinées avec des widgets (pas d'images à charger) :
// elles reprennent les vrais éléments de l'application (fiche pièce, paiement, suivi).
// Les valeurs affichées sont des exemples.

const _cardShadow = [BoxShadow(color: Color(0x33000000), blurRadius: 24, offset: Offset(0, 10))];

BoxDecoration _card([Color? color]) =>
    BoxDecoration(color: color ?? AppColors.surface, borderRadius: BorderRadius.circular(18), boxShadow: _cardShadow);

TextStyle get _title => TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.ink);
TextStyle get _muted => TextStyle(fontSize: 12, color: AppColors.muted);

/// 1. Le véhicule du client et les marques présentes en Côte d'Ivoire.
class VehicleIllustration extends StatelessWidget {
  const VehicleIllustration({super.key});

  static const _brands = ['TOYOTA', 'HYUNDAI', 'SUZUKI', 'CHERY', 'GEELY', 'CHANGAN', 'MG', 'BYD'];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 300,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final b in _brands)
                Container(
                  width: 54,
                  height: 54,
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                  ),
                  child: BrandMark(name: b, size: 32, color: Colors.white),
                ),
            ],
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: _card(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MON VÉHICULE',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(12)),
                      child: const BrandMark(name: 'TOYOTA', size: 32),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Toyota Corolla', style: _title),
                          SizedBox(height: 2),
                          Text('2018 · Essence', style: _muted),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(color: AppColors.greenSoft, borderRadius: BorderRadius.circular(10)),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle, size: 16, color: AppColors.green),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Seulement les pièces compatibles',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.greenDark),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 2. Fiches pièces : neuf et occasion, prix en FCFA, garantie.
class ProductIllustration extends StatelessWidget {
  const ProductIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 320,
      height: 340,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            top: 0,
            child: Transform.rotate(
              angle: -0.06,
              child: _PartCard(
                name: 'Alternateur',
                condition: 'Occasion',
                conditionColor: AppColors.warning,
                conditionBg: AppColors.warningSoft,
                price: '45 000 FCFA',
                icon: Icons.bolt,
                width: 180,
              ),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Transform.rotate(
              angle: 0.03,
              child: _PartCard(
                name: 'Plaquettes de frein avant',
                condition: 'Neuf',
                conditionColor: AppColors.greenDark,
                conditionBg: AppColors.greenSoft,
                price: '18 500 FCFA',
                icon: Icons.album_outlined,
                width: 200,
                stock: true,
              ),
            ),
          ),
          Positioned(
            left: 4,
            bottom: 24,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: _card(AppColors.orange),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.verified, size: 16, color: Colors.white),
                  SizedBox(width: 6),
                  Text(
                    'Compatibilité\ngarantie',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Colors.white, height: 1.15),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PartCard extends StatelessWidget {
  const _PartCard({
    required this.name,
    required this.condition,
    required this.conditionColor,
    required this.conditionBg,
    required this.price,
    required this.icon,
    required this.width,
    this.stock = false,
  });

  final String name;
  final String condition;
  final Color conditionColor;
  final Color conditionBg;
  final String price;
  final IconData icon;
  final double width;
  final bool stock;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(12),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 78,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 44, color: AppColors.inkSoft),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              _Pill(condition, fg: conditionColor, bg: conditionBg),
              if (stock) _Pill('En stock', fg: AppColors.pro, bg: AppColors.proSoft),
            ],
          ),
          const SizedBox(height: 6),
          Text(name, style: _title.copyWith(fontSize: 13.5), maxLines: 2),
          const SizedBox(height: 4),
          Text(
            price,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.orangeDark),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, {required this.fg, required this.bg});

  final String text;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: fg),
      ),
    );
  }
}

/// 3. Paiement Mobile Money (Wave, Orange Money) ou espèces.
class PaymentIllustration extends StatelessWidget {
  const PaymentIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 280,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: _card(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Total à payer', style: _muted),
                const SizedBox(height: 2),
                Text(
                  '18 500 FCFA',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppColors.ink),
                ),
                const SizedBox(height: 14),
                const Row(
                  children: [
                    Expanded(
                      child: _Operator('Orange\nMoney', bg: Color(0xFFFF7900), fg: Colors.white),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: _Operator('Wave', bg: Color(0xFF1DC3F0), fg: Colors.white),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _Operator('Espèces au retrait ou à la livraison', bg: AppColors.greenDark, fg: Colors.white),
                const SizedBox(height: 14),
                Container(
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(12)),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_outline, size: 16, color: Colors.white),
                      SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Paiement sécurisé',
                          style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.payments_outlined, size: 18, color: AppColors.orange),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'ou espèces au retrait ou à la livraison',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Operator extends StatelessWidget {
  const _Operator(this.name, {required this.bg, required this.fg});

  final String name;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 50,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Text(
        name,
        textAlign: TextAlign.center,
        style: TextStyle(color: fg, fontWeight: FontWeight.w900, fontSize: 12.5, height: 1.1),
      ),
    );
  }
}

/// 4. Suivi de commande et demande de pièce sur WhatsApp.
class DeliveryIllustration extends StatelessWidget {
  const DeliveryIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 290,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            decoration: _card(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Commande CMD-2027-0042', style: _title),
                SizedBox(height: 10),
                _Step('Commande confirmée', done: true),
                _Step('Pièce préparée', done: true),
                _Step('En livraison à Cocody', current: true),
                _Step('Livrée', last: true),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 250),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: Color(0xFFDCF8C6),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                  bottomRight: Radius.circular(4),
                ),
                boxShadow: _cardShadow,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.photo_camera_outlined, size: 18, color: AppColors.greenDark),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Je cherche un phare avant pour Hyundai Accent, voici la photo',
                      style: TextStyle(fontSize: 12.5, color: Color(0xFF1F2937), height: 1.3),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.label, {this.done = false, this.current = false, this.last = false});

  final String label;
  final bool done;
  final bool current;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final color = done ? AppColors.green : (current ? AppColors.orange : AppColors.border);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: done || current ? color : AppColors.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: color, width: 2),
                ),
                child: done
                    ? const Icon(Icons.check, size: 13, color: Colors.white)
                    : current
                    ? const Icon(Icons.local_shipping, size: 11, color: Colors.white)
                    : null,
              ),
              if (!last) Expanded(child: Container(width: 2, color: done ? AppColors.green : AppColors.border)),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 6 : 12),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: current ? FontWeight.w800 : FontWeight.w600,
                  color: done || current ? AppColors.ink : AppColors.muted,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
