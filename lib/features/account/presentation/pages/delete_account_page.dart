import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/bloc/action_cubit.dart';
import '../../../../core/di/injection.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../domain/repositories/account_repository.dart';
import '../widgets/account_widgets.dart';

/// Suppression du compte depuis l'application (exigence App Store 5.1.1 et Google Play).
class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({super.key});

  @override
  State<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _action = ActionCubit<void>();
  var _understood = false;

  @override
  void dispose() {
    _password.dispose();
    _action.close();
    super.dispose();
  }

  Future<void> _delete() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer définitivement ?'),
        content: const Text('Votre compte sera supprimé immédiatement. Cette action ne peut pas être annulée.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final auth = context.read<AuthBloc>();
    final repo = sl<AccountRepository>();
    final ok = await _action.run(() => repo.deleteAccount(_password.text));
    if (ok) auth.add(const AuthLogoutRequested(message: 'Votre compte a été supprimé.'));
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _action,
      child: BlocBuilder<ActionCubit<void>, ActionState<void>>(
        builder: (context, action) => Scaffold(
          appBar: AppBar(title: const Text('Supprimer mon compte')),
          body: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _Block(
                  icon: Icons.delete_forever_outlined,
                  color: AppColors.danger,
                  title: 'Sera supprimé',
                  lines: [
                    'Votre identifiant et votre mot de passe',
                    'Votre photo de profil',
                    'Votre garage et vos adresses de livraison',
                    'Votre panier et vos notifications',
                  ],
                ),
                const SizedBox(height: 12),
                _Block(
                  icon: Icons.inventory_2_outlined,
                  color: AppColors.muted,
                  title: 'Sera conservé (obligation légale)',
                  lines: [
                    'Vos commandes passées et leurs factures, détachées de votre compte',
                    'Les documents comptables, pour la durée prévue par la loi',
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Une commande en cours doit être livrée ou annulée avant la suppression.',
                  style: TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 20),
                if (action.error != null) ...[FormErrorBanner(action.error!), const SizedBox(height: 16)],
                CheckboxListTile(
                  value: _understood,
                  onChanged: (v) => setState(() => _understood = v ?? false),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text('Je comprends que cette suppression est définitive.'),
                ),
                const SizedBox(height: 8),
                PasswordField(
                  controller: _password,
                  label: 'Mot de passe pour confirmer',
                  textInputAction: TextInputAction.done,
                  validator: (v) => Validators.required(v, 'Indiquez votre mot de passe'),
                ),
              ],
            ),
          ),
          bottomNavigationBar: FormBottomBar(
            label: 'Supprimer mon compte',
            danger: true,
            busy: action.isRunning,
            onPressed: _understood ? _delete : null,
          ),
        ),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.icon, required this.color, required this.title, required this.lines});

  final IconData icon;
  final Color color;
  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(fontWeight: FontWeight.w800, color: color),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('•  ', style: TextStyle(color: AppColors.muted)),
                  Expanded(child: Text(l)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
