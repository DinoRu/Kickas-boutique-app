import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../../app/theme/app_colors.dart';

class Promo {
  const Promo({
    required this.title,
    required this.text,
    required this.cta,
    required this.icon,
    required this.colors,
    required this.onTap,
  });

  final String title;
  final String text;
  final String cta;
  final IconData icon;
  final List<Color> colors;
  final VoidCallback onTap;
}

/// Bannières qui défilent seules (pause pendant que le client les touche).
class PromoCarousel extends StatefulWidget {
  const PromoCarousel({super.key, required this.promos, this.interval = const Duration(seconds: 5)});

  final List<Promo> promos;
  final Duration interval;

  @override
  State<PromoCarousel> createState() => _PromoCarouselState();
}

class _PromoCarouselState extends State<PromoCarousel> {
  final _controller = PageController(viewportFraction: 0.92);
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _timer?.cancel();
    if (widget.promos.length < 2) return;
    _timer = Timer.periodic(widget.interval, (_) {
      if (!mounted || !_controller.hasClients) return;
      final next = (_index + 1) % widget.promos.length;
      _controller.animateToPage(next, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Animations réduites (accessibilité) : pas de défilement automatique.
    if (MediaQuery.disableAnimationsOf(context)) _timer?.cancel();
    return Column(
      children: [
        SizedBox(
          // Titre (2 lignes) + texte (2 lignes) + bouton : la bannière suit la taille de police.
          height: (52 + MediaQuery.textScalerOf(context).scale(100)).clamp(152.0, 240.0),
          child: Listener(
            onPointerDown: (_) => _timer?.cancel(),
            onPointerUp: (_) => _start(),
            child: PageView.builder(
              controller: _controller,
              itemCount: widget.promos.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: _Banner(promo: widget.promos[i]),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < widget.promos.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: i == _index ? 16 : 6,
                height: 6,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: i == _index ? AppColors.orange : AppColors.border,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.promo});

  final Promo promo;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${promo.title}. ${promo.text}',
      child: Material(
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: promo.colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
          ),
          child: InkWell(
            onTap: promo.onTap,
            child: ExcludeSemantics(
              child: Stack(
                children: [
                  Positioned(
                    right: -18,
                    bottom: -22,
                    child: Icon(promo.icon, size: 132, color: Colors.white.withValues(alpha: 0.16)),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 72, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          promo.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          promo.text,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: 12.5),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(20)),
                          child: Text(
                            promo.cta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: promo.colors.first, fontWeight: FontWeight.w800, fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
