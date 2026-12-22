import 'package:material_ui/material_ui.dart';

/// Dessine un QR code à partir de sa grille (une chaîne de « 0 »/« 1 » par rangée), avec la
/// marge blanche requise par les lecteurs.
class QrMatrix extends StatelessWidget {
  const QrMatrix({super.key, required this.modules, this.size = 200, this.semanticLabel});

  final List<String> modules;
  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: semanticLabel ?? 'QR code',
      child: Container(
        width: size,
        height: size,
        color: Colors.white,
        child: CustomPaint(painter: _QrPainter(modules)),
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.modules);

  final List<String> modules;

  @override
  void paint(Canvas canvas, Size size) {
    final n = modules.length;
    if (n == 0) return;
    const quiet = 2; // marge en modules (les lecteurs en demandent une)
    final cell = size.width / (n + quiet * 2);
    final paint = Paint()
      ..color = const Color(0xFF000000)
      ..isAntiAlias = false;
    final path = Path();
    for (var r = 0; r < n; r++) {
      final row = modules[r];
      for (var c = 0; c < row.length; c++) {
        if (row.codeUnitAt(c) == 0x31) {
          // Légère sur-largeur : pas de liseré blanc entre deux cases voisines.
          path.addRect(Rect.fromLTWH((c + quiet) * cell, (r + quiet) * cell, cell + 0.4, cell + 0.4));
        }
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _QrPainter old) => old.modules != modules;
}
