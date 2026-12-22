import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/di/injection.dart';
import '../../../../shared/widgets/brand_backdrop.dart';
import '../../../../shared/widgets/brand_logo.dart';
import '../../domain/onboarding_store.dart';
import '../widgets/onboarding_illustrations.dart';

class _Slide {
  const _Slide({
    required this.kicker,
    required this.icon,
    required this.accent,
    required this.title,
    required this.body,
    required this.art,
  });

  final String kicker;
  final IconData icon;

  /// Couleur de la lueur du fond et du badge : chaque écran a sa teinte.
  final Color accent;
  final String title;
  final String body;
  final Widget art;
}

const _slides = [
  _Slide(
    kicker: 'Compatibilité',
    icon: Icons.directions_car_filled_outlined,
    accent: AppColors.orange,
    title: 'La bonne pièce,\ndu premier coup',
    body:
        'Indiquez votre véhicule : Kickas ne vous montre que les pièces qui lui vont. '
        'Toyota, Hyundai, Suzuki, Chery, Geely…',
    art: VehicleIllustration(),
  ),
  _Slide(
    kicker: 'Qualité et prix',
    icon: Icons.verified_outlined,
    accent: Color(0xFFF59E0B),
    title: 'Neuf ou occasion,\nprix clair en FCFA',
    body:
        'État, prix et disponibilité sont affichés sur chaque pièce. '
        'Une pièce annoncée compatible ne va pas ? Elle vous est remboursée.',
    art: ProductIllustration(),
  ),
  _Slide(
    kicker: 'Paiement',
    icon: Icons.lock_outline,
    accent: Color(0xFF22C55E),
    title: 'Payez comme\nvous voulez',
    body:
        'Wave ou Orange Money, en toute sécurité. '
        'Ou en espèces, au point de retrait ou à la livraison.',
    art: PaymentIllustration(),
  ),
  _Slide(
    kicker: 'Livraison',
    icon: Icons.local_shipping_outlined,
    accent: Color(0xFF38BDF8),
    title: 'Livrée chez vous\nou à retirer',
    body:
        'Suivez votre commande étape par étape. Pièce introuvable ? '
        'Envoyez-nous une photo sur WhatsApp : on la cherche pour vous.',
    art: DeliveryIllustration(),
  ),
];

/// Présentation de Kickas, au premier lancement (avant la boutique).
///
/// Fond sombre de la marque, avec une lueur dont la couleur et la position suivent le glissement
/// entre les écrans. Actions dans la zone du pouce : bouton principal pleine largeur en bas,
/// « Passer » en haut, glissement latéral partout, segments de progression cliquables.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, this.from});

  /// Page demandée à l'ouverture (lien partagé, notification), transmise à la connexion.
  final String? from;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _pages = PageController();
  int _index = 0;

  bool get _last => _index == _slides.length - 1;

  /// Position continue (0 → 3) pendant le glissement, pour le fond et la barre de progression.
  double get _page => _pages.hasClients && _pages.position.haveDimensions ? (_pages.page ?? 0) : _index.toDouble();

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// « Commencer » : la boutique (ou le lien ouvert), sans compte.
  Future<void> _start() async {
    await sl<OnboardingStore>().markSeen();
    if (mounted) context.go(widget.from ?? Routes.home);
  }

  Future<void> _finish(String path) async {
    await sl<OnboardingStore>().markSeen();
    if (!mounted) return;
    final from = widget.from;
    context.go(from == null ? path : Uri(path: path, queryParameters: {'from': from}).toString());
  }

  void _go(int i) => _pages.animateToPage(i, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: BrandBackdrop.bottom,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AppColors.brand,
        body: Stack(
          children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _pages,
                builder: (_, _) => _Backdrop(page: _page),
              ),
            ),
            Column(
              children: [
                SizedBox(height: pad.top),
                _TopBar(
                  showSkip: !_last,
                  onSkip: () => _go(_slides.length - 1),
                  progress: AnimatedBuilder(
                    animation: _pages,
                    builder: (_, _) => _Progress(page: _page, count: _slides.length, onTap: _go),
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pages,
                    itemCount: _slides.length,
                    onPageChanged: (i) => setState(() => _index = i),
                    itemBuilder: (_, i) => _SlideView(slide: _slides[i]),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(24, 8, 24, pad.bottom + 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton(
                        onPressed: _last ? _start : () => _go(_index + 1),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(56),
                          backgroundColor: AppColors.orange,
                          foregroundColor: Colors.white,
                          textStyle: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(child: Text(_last ? 'Commencer' : 'Suivant')),
                            const SizedBox(width: 8),
                            const Icon(Icons.arrow_forward_rounded, size: 20),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: () => _finish(Routes.login),
                        style: TextButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          foregroundColor: Colors.white,
                        ),
                        child: Text.rich(
                          TextSpan(
                            text: 'Déjà client ? ',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontWeight: FontWeight.w500),
                            children: const [
                              TextSpan(
                                text: 'Se connecter',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.page});

  final double page;

  @override
  Widget build(BuildContext context) {
    final i = page.floor().clamp(0, _slides.length - 1);
    final j = (i + 1).clamp(0, _slides.length - 1);
    return BrandBackdrop(
      accent: Color.lerp(_slides[i].accent, _slides[j].accent, (page - i).clamp(0.0, 1.0))!,
      // La lueur glisse doucement d'un coin à l'autre au fil des écrans.
      progress: page / (_slides.length - 1),
      gridShift: page * 18,
      discTurn: page / 12,
    );
  }
}

// --- Haut d'écran -----------------------------------------------------------------------------

class _TopBar extends StatelessWidget {
  const _TopBar({required this.showSkip, required this.onSkip, required this.progress});

  final bool showSkip;
  final VoidCallback onSkip;
  final Widget progress;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 6, 16, 0),
      child: Column(
        children: [
          SizedBox(
            height: 48,
            child: Row(
              children: [
                const Flexible(
                  child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: BrandLogo(size: 22)),
                ),
                const Spacer(),
                if (showSkip)
                  TextButton(
                    // « Passer » mène au dernier écran, d'où l'on commence.
                    onPressed: onSkip,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.white.withValues(alpha: 0.1),
                      minimumSize: const Size(64, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    child: const Text('Passer'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Padding(padding: const EdgeInsets.only(right: 8), child: progress),
        ],
      ),
    );
  }
}

/// Barre segmentée : se remplit en suivant le doigt ; chaque segment mène à son écran.
class _Progress extends StatelessWidget {
  const _Progress({required this.page, required this.count, required this.onTap});

  final double page;
  final int count;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final current = page.round().clamp(0, count - 1);
    return Semantics(
      label: 'Étape ${current + 1} sur $count',
      child: Row(
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: SizedBox(
                      height: 4,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ColoredBox(color: Colors.white.withValues(alpha: 0.16)),
                          FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: (page - i + 1).clamp(0.0, 1.0),
                            child: const ColoredBox(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// --- Écran ------------------------------------------------------------------------------------

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide});

  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    // L'illustration prend la place libre et rétrécit si besoin. Petit écran ou grand texte :
    // la page défile, avec une illustration de hauteur fixe.
    return LayoutBuilder(
      builder: (context, box) {
        final roomy = box.maxHeight >= 470 && MediaQuery.textScalerOf(context).scale(10) <= 11.5;
        final art = Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          // Illustration = image : elle ne suit pas la taille de texte du téléphone.
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: MediaQuery.withNoTextScaling(child: slide.art),
            ),
          ),
        );
        if (roomy) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: art),
              _texts(),
            ],
          );
        }
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: 230, child: art),
              _texts(),
            ],
          ),
        );
      },
    );
  }

  Widget _texts() => Padding(
    padding: const EdgeInsets.fromLTRB(28, 0, 28, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Kicker(slide: slide),
        const SizedBox(height: 14),
        Text(
          slide.title,
          style: const TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            height: 1.12,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 12),
        Text(slide.body, style: TextStyle(fontSize: 15.5, color: Colors.white.withValues(alpha: 0.72), height: 1.5)),
      ],
    ),
  );
}

class _Kicker extends StatelessWidget {
  const _Kicker({required this.slide});

  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
        decoration: BoxDecoration(
          color: slide.accent.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: slide.accent.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(slide.icon, size: 15, color: slide.accent),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                slide.kicker.toUpperCase(),
                style: TextStyle(
                  color: Color.lerp(slide.accent, Colors.white, 0.35),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
