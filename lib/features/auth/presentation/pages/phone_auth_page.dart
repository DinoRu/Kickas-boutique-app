import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/config/env.dart';
import '../../../../core/config/features.dart';
import '../../../../core/di/injection.dart';
import '../../../../shared/support/support_links.dart';
import '../../../../shared/widgets/brand_backdrop.dart';
import '../../../../shared/widgets/brand_logo.dart';
import '../../domain/entities/phone_auth.dart';
import '../bloc/auth_bloc.dart';
import '../cubit/phone_auth_cubit.dart';
import '../widgets/phone_auth_widgets.dart';

/// Connexion et inscription : un seul écran, en trois étapes.
/// Numéro → code reçu par SMS (ou WhatsApp, [Features.whatsAppCode]) → (numéro nouveau) nom et profil.
///
/// En-tête sur le fond sombre de la marque (même univers que la présentation) ; le formulaire
/// est sur une feuille blanche, et l'action principale reste en bas, au-dessus du clavier.
class PhoneAuthPage extends StatelessWidget {
  const PhoneAuthPage({super.key, this.cubit});

  /// Remplaçable dans les tests.
  final PhoneAuthCubit? cubit;

  @override
  Widget build(BuildContext context) {
    final c = cubit;
    return c != null
        ? BlocProvider.value(value: c, child: const _PhoneAuthView())
        : BlocProvider(create: (_) => PhoneAuthCubit(sl()), child: const _PhoneAuthView());
  }
}

const _whatsAppGreen = Color(0xFF16A34A);

Color _accent(PhoneAuthStep step) => switch (step) {
  PhoneAuthStep.phone => AppColors.orange,
  PhoneAuthStep.code => const Color(0xFF38BDF8),
  PhoneAuthStep.profile => const Color(0xFF22C55E),
};

class _PhoneAuthView extends StatefulWidget {
  const _PhoneAuthView();

  @override
  State<_PhoneAuthView> createState() => _PhoneAuthViewState();
}

class _PhoneAuthViewState extends State<_PhoneAuthView> {
  final _phone = TextEditingController();
  final _phoneFocus = FocusNode();
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  final _name = TextEditingController();
  CustomerKind? _kind;

  PhoneAuthCubit get _cubit => context.read<PhoneAuthCubit>();

  @override
  void dispose() {
    for (final c in [_phone, _code, _name]) {
      c.dispose();
    }
    _phoneFocus.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  void _primary(PhoneAuthState s) {
    switch (s.step) {
      case PhoneAuthStep.phone:
        _cubit.sendCode(_phone.text);
      case PhoneAuthStep.code:
        if (_code.text.length < 6) {
          _codeFocus.requestFocus();
          return;
        }
        _cubit.verify(_code.text);
      case PhoneAuthStep.profile:
        FocusScope.of(context).unfocus();
        _cubit.completeProfile(name: _name.text, kind: _kind);
    }
  }

  void _back(PhoneAuthState s) {
    if (s.step == PhoneAuthStep.code) _cubit.editNumber();
  }

  void _return() {
    final router = GoRouter.of(context);
    final asked = GoRouterState.of(context).uri.queryParameters['from'];
    final from = asked != null && asked.startsWith('/boutique') ? asked : null;
    if (!router.canPop()) return router.go(from ?? Routes.home);
    if (from == null) return router.pop();
    Routes.isTab(from) ? router.go(from) : router.pushReplacement(from);
  }

  /// Continuer sans compte : retour à l'écran d'où l'on vient, sinon à la boutique.
  void _leave() {
    if (context.canPop()) return context.pop();
    final from = GoRouterState.of(context).uri.queryParameters['from'];
    context.go(from != null && Routes.guestAllowed(from) ? from : Routes.home);
  }

  void _help(PhoneAuthState s) {
    final number = s.challenge?.displayPhone;
    openExternal(
      context,
      supportWhatsApp(
        number == null
            ? 'Bonjour Kickas, j\'ai besoin d\'aide pour me connecter.'
            : 'Bonjour Kickas, j\'ai besoin d\'aide pour me connecter avec le $number.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<PhoneAuthCubit, PhoneAuthState>(
          listenWhen: (a, b) => b.user != null && a.user != b.user,
          listener: (context, s) => context.read<AuthBloc>().add(AuthLoggedIn(s.user!)),
        ),
        // Ouverte par-dessus un écran de la boutique : on y revient, ou on ouvre la page demandée.
        BlocListener<AuthBloc, AuthState>(
          listenWhen: (a, b) => a.status != b.status && b.status == AuthStatus.authenticated,
          listener: (_, _) => _return(),
        ),
        // Nouveau code, ou code refusé : on vide les cases et on garde le clavier ouvert.
        BlocListener<PhoneAuthCubit, PhoneAuthState>(
          listenWhen: (a, b) =>
              (b.codeRejected && !a.codeRejected) || (a.challenge != b.challenge) || (a.step != b.step),
          listener: (context, s) {
            if (s.step == PhoneAuthStep.code) {
              _code.clear();
              _codeFocus.requestFocus();
            }
          },
        ),
      ],
      child: BlocBuilder<PhoneAuthCubit, PhoneAuthState>(
        builder: (context, s) {
          final mq = MediaQuery.of(context);
          // Petit écran, grand texte, ou clavier ouvert sur un écran bas : l'en-tête se réduit
          // au titre et les mentions légales passent dans la partie qui défile.
          final tight = mq.size.height < 700 || mq.textScaler.scale(10) > 11.5;
          final compact = tight || (mq.viewInsets.bottom > 0 && mq.size.height < 760);
          return PopScope(
            canPop: s.step == PhoneAuthStep.phone,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _back(s);
            },
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle.light.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: AppColors.surface,
                systemNavigationBarIconBrightness: Brightness.dark,
              ),
              child: Scaffold(
                backgroundColor: AppColors.brand,
                body: Stack(
                  children: [
                    Positioned.fill(
                      child: TweenAnimationBuilder<Color?>(
                        tween: ColorTween(end: _accent(s.step)),
                        duration: const Duration(milliseconds: 500),
                        builder: (_, color, _) => BrandBackdrop(
                          accent: color ?? AppColors.orange,
                          progress: s.step.index / 2,
                          discTop: 20,
                          discTurn: s.step.index / 10,
                        ),
                      ),
                    ),
                    Column(
                      children: [
                        SizedBox(height: mq.padding.top),
                        _TopBar(
                          onBack: s.step == PhoneAuthStep.code ? () => _back(s) : null,
                          onClose: s.step == PhoneAuthStep.phone && !s.busy ? _leave : null,
                          onHelp: () => _help(s),
                        ),
                        _Header(state: s, compact: compact),
                        Expanded(
                          child: _Sheet(state: s, body: _step(s), legalInBar: !tight, onPrimary: () => _primary(s)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _step(PhoneAuthState s) => switch (s.step) {
    PhoneAuthStep.phone => _PhoneStep(
      controller: _phone,
      focusNode: _phoneFocus,
      state: s,
      onSubmit: () => _primary(s),
    ),
    PhoneAuthStep.code => _CodeStep(controller: _code, focusNode: _codeFocus, state: s),
    PhoneAuthStep.profile => _ProfileStep(
      controller: _name,
      state: s,
      kind: _kind,
      onKind: (k) => setState(() => _kind = k),
    ),
  };
}

// --- En-tête sombre ---------------------------------------------------------------------------

class _TopBar extends StatelessWidget {
  const _TopBar({this.onBack, this.onClose, required this.onHelp});

  final VoidCallback? onBack;
  final VoidCallback? onClose;
  final VoidCallback onHelp;

  @override
  Widget build(BuildContext context) {
    final round = IconButton.styleFrom(
      foregroundColor: Colors.white,
      backgroundColor: Colors.white.withValues(alpha: 0.1),
      fixedSize: const Size(44, 44),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            SizedBox(
              width: 48,
              child: onBack == null && onClose == null
                  ? null
                  : IconButton(
                      onPressed: onBack ?? onClose,
                      tooltip: onBack != null ? 'Modifier le numéro' : 'Continuer sans compte',
                      style: round,
                      icon: Icon(onBack != null ? Icons.arrow_back_rounded : Icons.close_rounded),
                    ),
            ),
            const Expanded(
              child: Center(
                child: FittedBox(fit: BoxFit.scaleDown, child: BrandLogo(size: 21)),
              ),
            ),
            SizedBox(
              width: 48,
              child: IconButton(
                onPressed: onHelp,
                tooltip: 'Aide',
                style: round,
                icon: const Icon(Icons.support_agent_rounded, size: 22),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.state, required this.compact});

  final PhoneAuthState state;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final c = s.challenge;
    final accent = _accent(s.step);
    final (IconData icon, String kicker, String title, InlineSpan subtitle) = switch (s.step) {
      PhoneAuthStep.phone => (
        Icons.lock_outline_rounded,
        'Connexion ou inscription',
        'Votre numéro de téléphone',
        const TextSpan(text: 'Un code suffit : pas de mot de passe à retenir.'),
      ),
      PhoneAuthStep.code => (
        Icons.sms_outlined,
        'Vérification',
        'Entrez le code reçu',
        TextSpan(
          text: 'Code à 6 chiffres envoyé par ${c?.channel.label ?? 'SMS'} au ',
          children: [
            TextSpan(
              text: c?.displayPhone ?? '',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
            ),
            const TextSpan(text: '.'),
          ],
        ),
      ),
      PhoneAuthStep.profile => (
        Icons.verified_rounded,
        c == null ? 'Numéro vérifié' : 'Numéro vérifié · ${c.displayPhone}',
        'Bienvenue sur Kickas',
        const TextSpan(text: 'Dernière étape : dites-nous qui vous êtes pour vous proposer les bonnes pièces.'),
      ),
    };
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      child: Padding(
        key: ValueKey(s.step),
        padding: EdgeInsets.fromLTRB(24, compact ? 8 : 18, 24, compact ? 16 : 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!compact) ...[_Kicker(icon: icon, label: kicker, accent: accent), const SizedBox(height: 14)],
            Text(
              title,
              style: TextStyle(
                fontSize: compact ? 22 : 28,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                height: 1.15,
                letterSpacing: -0.3,
              ),
            ),
            if (!compact) ...[
              const SizedBox(height: 8),
              Text.rich(
                subtitle,
                style: TextStyle(fontSize: 15, color: Colors.white.withValues(alpha: 0.72), height: 1.45),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Kicker extends StatelessWidget {
  const _Kicker({required this.icon, required this.label, required this.accent});

  final IconData icon;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: accent),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: Color.lerp(accent, Colors.white, 0.4),
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --- Feuille blanche ---------------------------------------------------------------------------

class _Sheet extends StatelessWidget {
  const _Sheet({required this.state, required this.body, required this.legalInBar, required this.onPrimary});

  final PhoneAuthState state;
  final Widget body;
  final bool legalInBar;
  final VoidCallback onPrimary;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0.05, 0), end: Offset.zero).animate(a),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(
                  key: ValueKey(state.step),
                  child: !legalInBar && state.step == PhoneAuthStep.phone
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [body, const SizedBox(height: 20), const _LegalNotice()],
                        )
                      : body,
                ),
              ),
            ),
          ),
          _BottomBar(state: state, showLegal: legalInBar, onPressed: onPrimary),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.ink),
    ),
  );
}

// --- Étape 1 : numéro --------------------------------------------------------------------------

class _PhoneStep extends StatelessWidget {
  const _PhoneStep({required this.controller, required this.focusNode, required this.state, required this.onSubmit});

  final TextEditingController controller;
  final FocusNode focusNode;
  final PhoneAuthState state;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final session = context.select((AuthBloc b) => b.state.message);
    final cubit = context.read<PhoneAuthCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (session != null && state.error == null) _Notice(session),
        const _FieldLabel('Numéro mobile'),
        PhoneNumberField(
          controller: controller,
          focusNode: focusNode,
          onSubmitted: onSubmit,
          error: state.error,
          enabled: !state.busy,
        ),
        const SizedBox(height: 22),
        if (Features.whatsAppCode) ...[
          const _FieldLabel('Recevoir le code par'),
          Row(
            children: [
              Expanded(
                child: ChoiceTile(
                  icon: Icons.sms_outlined,
                  label: 'SMS',
                  hint: 'Sur ce téléphone',
                  selected: state.channel == OtpChannel.sms,
                  onTap: state.busy ? null : () => cubit.setChannel(OtpChannel.sms),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ChoiceTile(
                  icon: Icons.chat_outlined,
                  label: 'WhatsApp',
                  hint: 'Message WhatsApp',
                  accent: _whatsAppGreen,
                  selected: state.channel == OtpChannel.whatsapp,
                  onTap: state.busy ? null : () => cubit.setChannel(OtpChannel.whatsapp),
                ),
              ),
            ],
          ),
        ] else
          Text('Vous recevrez un code par SMS.', style: TextStyle(fontSize: 14, color: AppColors.muted)),
        const SizedBox(height: 24),
        const _TrustRow(),
      ],
    );
  }
}

class _TrustRow extends StatelessWidget {
  const _TrustRow();

  @override
  Widget build(BuildContext context) {
    Widget item(IconData icon, String label) => Expanded(
      child: Column(
        children: [
          Icon(icon, color: AppColors.inkSoft, size: 20),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: AppColors.muted, fontWeight: FontWeight.w600, height: 1.25),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
      decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          item(Icons.verified_outlined, 'Compatibilité\ngarantie'),
          item(Icons.account_balance_wallet_outlined, 'Paiement\nMobile Money'),
          item(Icons.replay_rounded, 'Retour\n7 jours'),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.proSoft, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Icon(Icons.info_outline, size: 20, color: AppColors.pro),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: AppColors.pro, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

// --- Étape 2 : code ----------------------------------------------------------------------------

class _CodeStep extends StatelessWidget {
  const _CodeStep({required this.controller, required this.focusNode, required this.state});

  final TextEditingController controller;
  final FocusNode focusNode;
  final PhoneAuthState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PhoneAuthCubit>();
    final c = state.challenge!;
    final other = state.channel.other;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Numéro utilisé, modifiable d'un geste.
        Container(
          padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
          decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(14)),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      c.channel == OtpChannel.whatsapp ? Icons.chat_outlined : Icons.sms_outlined,
                      size: 18,
                      color: AppColors.muted,
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        '+225 ${c.displayPhone}',
                        style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink, fontSize: 15),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: state.busy ? null : cubit.editNumber,
                style: TextButton.styleFrom(foregroundColor: AppColors.orangeDark),
                child: const Text('Modifier le numéro', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        if (c.debugCode != null)
          _DebugCode(
            code: c.debugCode!,
            onFill: () {
              controller.text = c.debugCode!;
              cubit.verify(c.debugCode!);
            },
          ),
        OtpCodeInput(
          controller: controller,
          focusNode: focusNode,
          error: state.codeRejected,
          enabled: !state.busy,
          onCompleted: cubit.verify,
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 40,
          child: Center(
            child: state.busy
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.orange),
                  )
                : state.error != null
                ? Text(
                    state.error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700, fontSize: 14),
                  )
                : null,
          ),
        ),
        ResendCountdown(resendAt: state.resendAt, onResend: () => cubit.resend()),
        if (Features.whatsAppCode) ...[
          const SizedBox(height: 18),
          _AltChannel(
            channel: other,
            onTap: () {
              if (cubit.canResend) {
                cubit.resend(channel: other);
              } else {
                showAppSnack(context, 'Patientez la fin du décompte pour recevoir un nouveau code.');
              }
            },
          ),
        ],
      ],
    );
  }
}

void showAppSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
}

class _AltChannel extends StatelessWidget {
  const _AltChannel({required this.channel, required this.onTap});

  final OtpChannel channel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wa = channel == OtpChannel.whatsapp;
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.border, width: 1.5),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: wa ? AppColors.greenSoft : AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  wa ? Icons.chat_outlined : Icons.sms_outlined,
                  color: wa ? _whatsAppGreen : AppColors.inkSoft,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: 'Pas reçu ?\n',
                    style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink, height: 1.35),
                    children: [
                      TextSpan(
                        text: 'Recevoir le code par ${channel.label}',
                        style: TextStyle(fontWeight: FontWeight.w500, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Développement seulement : l'API n'envoie pas de SMS et renvoie le code.
class _DebugCode extends StatelessWidget {
  const _DebugCode({required this.code, required this.onFill});

  final String code;
  final VoidCallback onFill;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warningBorder),
      ),
      child: Row(
        children: [
          Icon(Icons.science_outlined, size: 18, color: AppColors.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Mode test : code $code',
              style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.w700),
            ),
          ),
          TextButton(
            onPressed: onFill,
            style: TextButton.styleFrom(foregroundColor: AppColors.warning),
            child: const Text('Remplir'),
          ),
        ],
      ),
    );
  }
}

// --- Étape 3 : profil --------------------------------------------------------------------------

class _ProfileStep extends StatelessWidget {
  const _ProfileStep({required this.controller, required this.state, required this.kind, required this.onKind});

  final TextEditingController controller;
  final PhoneAuthState state;
  final CustomerKind? kind;
  final ValueChanged<CustomerKind> onKind;

  static const _icons = {
    CustomerKind.particulier: Icons.person_outline_rounded,
    CustomerKind.mecanicien: Icons.build_outlined,
    CustomerKind.revendeur: Icons.storefront_outlined,
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _FieldLabel('Votre nom'),
        TextField(
          controller: controller,
          autofocus: true,
          enabled: !state.busy,
          textCapitalization: TextCapitalization.words,
          autofillHints: const [AutofillHints.name],
          textInputAction: TextInputAction.done,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          decoration: const InputDecoration(
            hintText: 'Kouassi Yao ou Garage du Plateau',
            prefixIcon: Icon(Icons.badge_outlined),
          ),
        ),
        const SizedBox(height: 22),
        const _FieldLabel('Vous êtes'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final k in CustomerKind.values) ...[
              if (k != CustomerKind.values.first) const SizedBox(width: 8),
              Expanded(
                child: ChoiceTile(
                  vertical: true,
                  icon: _icons[k]!,
                  label: k.label,
                  hint: k.hint,
                  selected: kind == k,
                  onTap: state.busy ? null : () => onKind(k),
                ),
              ),
            ],
          ],
        ),
        if (state.error != null) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(Icons.error_outline, size: 18, color: AppColors.danger),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  state.error!,
                  style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

// --- Bas de feuille : action principale ---------------------------------------------------------

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.state, required this.showLegal, required this.onPressed});

  final PhoneAuthState state;
  final bool showLegal;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    // Barre de gestes iOS / Android : on la respecte quand le clavier est fermé.
    final bottom = mq.viewInsets.bottom > 0 ? 12.0 : mq.padding.bottom + 12;
    final label = switch (state.step) {
      PhoneAuthStep.phone => 'Recevoir le code',
      PhoneAuthStep.code => 'Valider',
      PhoneAuthStep.profile => 'Créer mon compte',
    };
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 8, 24, bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            onPressed: state.busy ? null : onPressed,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              backgroundColor: AppColors.orange,
              foregroundColor: Colors.white,
              disabledBackgroundColor: AppColors.orange.withValues(alpha: 0.55),
              disabledForegroundColor: Colors.white,
              textStyle: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            child: state.busy && state.step != PhoneAuthStep.code
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(child: Text(label)),
                      const SizedBox(width: 8),
                      const Icon(Icons.arrow_forward_rounded, size: 20),
                    ],
                  ),
          ),
          if (showLegal && state.step == PhoneAuthStep.phone) ...[const SizedBox(height: 12), const _LegalNotice()],
        ],
      ),
    );
  }
}

class _LegalNotice extends StatefulWidget {
  const _LegalNotice();

  @override
  State<_LegalNotice> createState() => _LegalNoticeState();
}

class _LegalNoticeState extends State<_LegalNotice> {
  late final _terms = TapGestureRecognizer()..onTap = () => openExternal(context, Uri.parse(Env.termsUrl));
  late final _privacy = TapGestureRecognizer()..onTap = () => openExternal(context, Uri.parse(Env.privacyUrl));

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final link = TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700, decoration: TextDecoration.underline);
    return Text.rich(
      TextSpan(
        text: 'En continuant, vous acceptez nos ',
        children: [
          TextSpan(text: 'conditions de vente', style: link, recognizer: _terms),
          const TextSpan(text: ' et notre '),
          TextSpan(text: 'politique de confidentialité', style: link, recognizer: _privacy),
          const TextSpan(text: '.'),
        ],
      ),
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 12, color: AppColors.muted, height: 1.4),
    );
  }
}
