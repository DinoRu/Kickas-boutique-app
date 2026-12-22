import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../domain/entities/profile.dart';
import '../bloc/account_cubit.dart';
import '../widgets/account_widgets.dart';

/// Profil : photo, nom, téléphone ; accès aux informations, au compte pro et aux paramètres.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(create: (_) => AccountCubit(sl())..load(), child: const _ProfileView());
  }
}

class _ProfileView extends StatelessWidget {
  const _ProfileView();

  Future<void> _open(BuildContext context, String route) async {
    final cubit = context.read<AccountCubit>();
    await context.push(route);
    await cubit.load();
  }

  Future<void> _editPhoto(BuildContext context, Profile profile) async {
    final cubit = context.read<AccountCubit>();
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Prendre une photo'),
              onTap: () => Navigator.pop(context, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choisir dans la galerie'),
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
            if (profile.avatarUrl != null)
              ListTile(
                leading: Icon(Icons.delete_outline, color: AppColors.danger),
                title: Text('Supprimer la photo', style: TextStyle(color: AppColors.danger)),
                onTap: () => Navigator.pop(context, 'remove'),
              ),
          ],
        ),
      ),
    );
    if (choice == null) return;
    if (choice == 'remove') return cubit.removeAvatar();
    final file = await ImagePicker().pickImage(
      source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1200,
      imageQuality: 85,
      preferredCameraDevice: CameraDevice.front,
    );
    if (file != null) await cubit.setAvatar(file.path);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: BlocConsumer<AccountCubit, AccountState>(
        listenWhen: (a, b) => b.error != null && a.error != b.error && b.profile != null,
        listener: (context, state) => showSnack(context, state.error!, error: true),
        builder: (context, state) {
          final cubit = context.read<AccountCubit>();
          if (state.status.isFailure) return ErrorView(message: state.error ?? '', onRetry: cubit.load);
          final profile = state.profile;
          if (profile == null) return const LoadingView();
          final s = profile.stats;
          final company = profile.clientName.isNotEmpty && profile.clientName != profile.fullName
              ? profile.clientName
              : null;
          return ListView(
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              Container(
                padding: EdgeInsets.fromLTRB(8, MediaQuery.paddingOf(context).top + 4, 8, 22),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
                ),
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: BackButton(color: AppColors.orange),
                    ),
                    Semantics(
                      button: true,
                      label: 'Modifier la photo de profil',
                      child: GestureDetector(
                        onTap: state.avatarBusy ? null : () => _editPhoto(context, profile),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            ProfileAvatar(profile: profile, size: 96, busy: state.avatarBusy),
                            Positioned(
                              right: -2,
                              bottom: -2,
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: AppColors.orange,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: AppColors.surface, width: 2.5),
                                ),
                                child: const Icon(Icons.photo_camera, size: 15, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      profile.fullName,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.ink),
                    ),
                    if (company != null)
                      Text(
                        company,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.ink),
                      ),
                    if (profile.phone != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(Fmt.phone(profile.phone!), style: TextStyle(fontSize: 15, color: AppColors.muted)),
                      ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _SquareAction(
                          icon: Icons.badge_outlined,
                          label: 'Mes infos',
                          onTap: () => _open(context, Routes.accountInfo),
                        ),
                        _SquareAction(
                          icon: Icons.storefront_outlined,
                          label: 'Compte pro',
                          onTap: () => _open(context, Routes.pro),
                        ),
                        _SquareAction(
                          icon: Icons.settings_outlined,
                          label: 'Paramètres',
                          onTap: () => context.push(Routes.settings),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                child: SoftCard(
                  title: 'En chiffres',
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      Row(
                        spacing: 8,
                        children: [
                          _Figure(value: '${s.ordersTotal}', label: 'Commandes'),
                          _Figure(value: '${s.ordersInProgress}', label: 'En cours'),
                          _Figure(value: Fmt.price(s.totalSpent), label: 'Achats'),
                        ],
                      ),
                      if (profile.memberSince != null)
                        Text(
                          'Client Kickas depuis ${Fmt.monthYear(profile.memberSince)}',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13.5, color: AppColors.muted),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SquareAction extends StatelessWidget {
  const _SquareAction({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Column(
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(20)),
                child: Icon(icon, size: 30, color: AppColors.ink),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14, color: AppColors.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              child: Text(
                value,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
              ),
            ),
            Text(label, maxLines: 1, style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
          ],
        ),
      ),
    );
  }
}
