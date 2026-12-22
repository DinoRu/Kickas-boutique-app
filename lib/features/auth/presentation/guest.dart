import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import 'bloc/auth_bloc.dart';

/// La boutique se consulte sans compte ; commander, écrire à l'équipe ou aimer une vidéo demande
/// de se connecter. Ces outils ouvrent la connexion par-dessus l'écran en cours, puis y reviennent.

bool isSignedIn(BuildContext context) => context.read<AuthBloc>().state.status == AuthStatus.authenticated;

/// Ouvre la connexion si besoin. Vrai si le client est connecté au retour.
Future<bool> ensureSignedIn(BuildContext context) async {
  final auth = context.read<AuthBloc>();
  if (auth.state.status != AuthStatus.authenticated) await GoRouter.of(context).push(Routes.login);
  return auth.state.status == AuthStatus.authenticated;
}

/// Ouvre une page réservée aux clients. `extra` survit à la connexion, ce que `?from=` ne permet pas.
Future<void> pushSignedIn(BuildContext context, String location, {Object? extra}) async {
  final router = GoRouter.of(context);
  if (await ensureSignedIn(context)) router.push(location, extra: extra);
}

/// Recrée l'écran quand le client se connecte ou se déconnecte : véhicule, commande en cours et
/// prix pro d'un compte ne doivent ni manquer ni rester affichés après.
class SessionScope extends StatelessWidget {
  const SessionScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => BlocSelector<AuthBloc, AuthState, String?>(
    selector: (s) => s.user?.id,
    builder: (_, id) => KeyedSubtree(key: ValueKey(id), child: child),
  );
}

/// Onglet réservé aux clients : un visiteur y trouve ce qu'il y gagnerait, et la connexion.
class SignedInOnly extends StatelessWidget {
  const SignedInOnly({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    required this.child,
    this.showSettings = false,
  });

  final IconData icon;
  final String title;
  final String text;
  final bool showSettings;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final signedIn = context.select((AuthBloc b) => b.state.status == AuthStatus.authenticated);
    if (signedIn) return SessionScope(child: child);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.orange.withValues(alpha: 0.1)),
                    child: Icon(icon, size: 52, color: AppColors.orange),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ink),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    text,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14.5, height: 1.4, color: AppColors.muted),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () => ensureSignedIn(context),
                    child: const Text('Se connecter ou créer un compte', textAlign: TextAlign.center),
                  ),
                  if (showSettings) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () => context.push(Routes.settings),
                      icon: const Icon(Icons.settings_outlined),
                      label: const Text('Paramètres'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
