import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';

/// Fond sombre de Kickas (présentation, connexion) : dégradé violet nuit, lueur colorée,
/// trame de points façon plan technique et disque de frein en filigrane. Purement décoratif.
class BrandBackdrop extends StatelessWidget {
  const BrandBackdrop({
    super.key,
    this.accent = AppColors.orange,
    this.progress = 0,
    this.gridShift = 0,
    this.discTurn = 0,
    this.discTop = 150,
  });

  /// Couleur de bas d'écran (à reprendre pour la barre de navigation Android).
  static const bottom = Color(0xFF0E0A26);

  /// Teinte de la lueur principale.
  final Color accent;

  /// 0 → 1 : déplace les lueurs d'un côté à l'autre.
  final double progress;
  final double gridShift;

  /// Rotation du disque, en tours.
  final double discTurn;
  final double discTop;

  @override
  Widget build(BuildContext context) {
    final t = progress;
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF241A63), AppColors.ink, bottom],
            stops: [0, 0.55, 1],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _Glow(center: Alignment(-0.9 + 1.6 * t, -0.5), color: accent, opacity: 0.42, radius: 0.95),
            _Glow(center: Alignment(1.1 - 1.4 * t, 0.4), color: AppColors.pro, opacity: 0.38, radius: 0.85),
            RepaintBoundary(
              child: CustomPaint(painter: _GridPainter(shift: gridShift)),
            ),
            Positioned(
              right: -150,
              top: discTop,
              child: Transform.rotate(
                angle: discTurn * 2 * math.pi,
                child: const SizedBox.square(dimension: 300, child: CustomPaint(painter: _DiscPainter())),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.center, required this.color, required this.opacity, required this.radius});

  final Alignment center;
  final Color color;
  final double opacity;
  final double radius;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: RadialGradient(
        center: center,
        radius: radius,
        colors: [
          color.withValues(alpha: opacity),
          color.withValues(alpha: 0),
        ],
      ),
    ),
  );
}

/// Trame de points qui s'efface vers le bas.
class _GridPainter extends CustomPainter {
  const _GridPainter({required this.shift});

  final double shift;

  @override
  void paint(Canvas canvas, Size size) {
    const step = 22.0;
    final limit = size.height * 0.62;
    final paint = Paint();
    for (var y = step; y < limit; y += step) {
      paint.color = Colors.white.withValues(alpha: 0.085 * (1 - y / limit));
      for (var x = -(shift % step); x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1.1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => old.shift != shift;
}

class _DiscPainter extends CustomPainter {
  const _DiscPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final color = Colors.white.withValues(alpha: 0.05);
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(c, r - 16, stroke..strokeWidth = 30);
    canvas.drawCircle(c, r * 0.44, stroke..strokeWidth = 2);
    canvas.drawCircle(c, r * 0.18, stroke..strokeWidth = 10);
    final fill = Paint()..color = color;
    for (var i = 0; i < 5; i++) {
      final a = i * 2 * math.pi / 5;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * r * 0.31, 7, fill);
    }
  }

  @override
  bool shouldRepaint(_DiscPainter old) => false;
}
