import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/router/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/theme_controller.dart';
import '../../../../core/config/env.dart';
import '../../../../core/media/video_autoplay.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../widgets/account_widgets.dart';

/// Paramètres : notifications, sécurité, langue et devise, informations légales, déconnexion.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<void> _launch(BuildContext context, Uri uri) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) showSnack(context, 'Impossible d\'ouvrir ce lien sur ce téléphone.', error: true);
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Se déconnecter ?'),
        content: const Text('Votre panier et vos commandes restent enregistrés sur votre compte.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Se déconnecter')),
        ],
      ),
    );
    if (ok == true && context.mounted) context.read<AuthBloc>().add(const AuthLogoutRequested());
  }

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthBloc b) => b.state.user);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: AppColors.surface,
        centerTitle: true,
        leading: const BackButton(color: AppColors.orange),
        title: const Text('Paramètres'),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(bottom: Radius.circular(24))),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 28),
        children: [
          if (user != null) ...[
            SoftCard(
              child: PlainRow(
                title: 'Notifications',
                subtitle: 'Commandes, paiements, messages',
                divider: false,
                onTap: () => context.push(Routes.notifications),
              ),
            ),
            const SizedBox(height: 10),
            SoftCard(
              title: 'Sécurité',
              child: PlainRow(
                title: 'Mot de passe',
                subtitle: 'Identifiant : ${user.username}',
                divider: false,
                onTap: () => context.push(Routes.security),
              ),
            ),
            const SizedBox(height: 10),
          ],
          const SoftCard(title: 'Apparence', padding: EdgeInsets.fromLTRB(12, 4, 12, 12), child: _ThemePicker()),
          const SizedBox(height: 10),
          const SoftCard(title: 'Lecture des vidéos', child: _AutoplayPicker()),
          const SizedBox(height: 10),
          SoftCard(
            title: 'Langue et devise',
            child: Column(
              children: [
                PlainRow(
                  title: 'Langue',
                  value: 'Français',
                  leading: Icon(Icons.language_rounded, color: AppColors.ink),
                ),
                PlainRow(
                  title: 'Devise',
                  value: 'FCFA',
                  leading: Icon(Icons.payments_outlined, color: AppColors.ink),
                  divider: false,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SoftCard(
            title: 'Informations',
            child: Column(
              children: [
                PlainRow(
                  title: 'Conditions générales de vente',
                  trailing: Icon(Icons.open_in_new, size: 18, color: AppColors.muted),
                  onTap: () => _launch(context, Uri.parse(Env.termsUrl)),
                ),
                PlainRow(
                  title: 'Politique de confidentialité',
                  trailing: Icon(Icons.open_in_new, size: 18, color: AppColors.muted),
                  onTap: () => _launch(context, Uri.parse(Env.privacyUrl)),
                ),
                FutureBuilder<PackageInfo>(
                  future: PackageInfo.fromPlatform(),
                  builder: (context, snap) => PlainRow(
                    title: 'Version de l\'application',
                    value: snap.data == null ? '…' : '${snap.data!.version} (${snap.data!.buildNumber})',
                    divider: false,
                  ),
                ),
              ],
            ),
          ),
          if (user != null) ...[
            const SizedBox(height: 10),
            SoftCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                spacing: 10,
                children: [
                  _PillButton(
                    label: 'Se déconnecter',
                    color: AppColors.orangeDark,
                    onTap: () => _confirmLogout(context),
                  ),
                  _PillButton(
                    label: 'Supprimer mon compte',
                    color: AppColors.danger,
                    onTap: () => context.push(Routes.deleteAccount),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Text(
            'Kickas · un produit de DFG Group',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({required this.label, required this.color, required this.onTap});

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: SizedBox(
          height: 54,
          width: double.infinity,
          child: Center(
            child: Text(
              label,
              style: TextStyle(color: color, fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }
}

/// Choix du thème : réglage du téléphone, clair ou sombre (appliqué tout de suite et mémorisé).
class _ThemePicker extends StatelessWidget {
  const _ThemePicker();

  static const _options = [
    (ThemeMode.system, Icons.brightness_auto_rounded, 'Automatique'),
    (ThemeMode.light, Icons.light_mode_rounded, 'Clair'),
    (ThemeMode.dark, Icons.dark_mode_rounded, 'Sombre'),
  ];

  @override
  Widget build(BuildContext context) {
    final mode = context.watch<ThemeController>().state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          spacing: 8,
          children: [
            for (final (value, icon, label) in _options)
              Expanded(
                child: Semantics(
                  selected: value == mode,
                  button: true,
                  child: Material(
                    color: value == mode ? AppColors.orangeSoft : AppColors.surfaceAlt,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: value == mode ? AppColors.orange : AppColors.border, width: 1.5),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => context.read<ThemeController>().select(value),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Column(
                          spacing: 6,
                          children: [
                            Icon(icon, color: value == mode ? AppColors.orangeDark : AppColors.muted),
                            Text(
                              label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: value == mode ? FontWeight.w800 : FontWeight.w600,
                                color: value == mode ? AppColors.orangeDark : AppColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          mode == ThemeMode.system ? 'Suit le réglage clair / sombre du téléphone.' : 'Appliqué sur cet appareil.',
          style: TextStyle(fontSize: 12, color: AppColors.muted),
        ),
      ],
    );
  }
}

/// Économie de data : quand lancer les vidéos des statuts sans attendre un appui.
class _AutoplayPicker extends StatelessWidget {
  const _AutoplayPicker();

  static const _options = [
    (VideoAutoplay.always, 'Toujours', 'Wi-Fi et données mobiles'),
    (VideoAutoplay.wifi, 'En Wi-Fi seulement', 'Avec les données mobiles, vous touchez pour lire'),
    (VideoAutoplay.never, 'Jamais', 'Vous touchez toujours pour lire'),
  ];

  @override
  Widget build(BuildContext context) {
    final current = context.watch<VideoAutoplayController>().state;
    return Column(
      children: [
        for (final (value, title, subtitle) in _options)
          Semantics(
            selected: value == current,
            child: PlainRow(
              title: title,
              subtitle: subtitle,
              divider: value != VideoAutoplay.never,
              trailing: Icon(
                value == current ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                color: value == current ? AppColors.orange : AppColors.muted,
              ),
              onTap: () => context.read<VideoAutoplayController>().select(value),
            ),
          ),
      ],
    );
  }
}
