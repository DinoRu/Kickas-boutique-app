import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/bloc/action_cubit.dart';
import '../../../../core/di/injection.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../domain/repositories/account_repository.dart';
import '../widgets/account_widgets.dart';

/// Changement du mot de passe ; les autres appareils sont déconnectés par le serveur.
class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  final _action = ActionCubit<void>();

  @override
  void dispose() {
    for (final c in [_current, _next, _confirm]) {
      c.dispose();
    }
    _action.close();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final repo = sl<AccountRepository>();
    final ok = await _action.run(() => repo.changePassword(current: _current.text, next: _next.text));
    if (ok && mounted) {
      showSnack(context, 'Mot de passe modifié. Vos autres appareils ont été déconnectés.');
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _action,
      child: BlocBuilder<ActionCubit<void>, ActionState<void>>(
        builder: (context, action) => Scaffold(
          appBar: AppBar(title: const Text('Mot de passe')),
          body: Form(
            key: _form,
            child: AutofillGroup(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Choisissez un mot de passe d\'au moins 8 caractères que vous n\'utilisez pas ailleurs.',
                    style: TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 16),
                  if (action.error != null) ...[FormErrorBanner(action.error!), const SizedBox(height: 16)],
                  PasswordField(
                    controller: _current,
                    label: 'Mot de passe actuel',
                    validator: (v) => Validators.required(v, 'Indiquez votre mot de passe actuel'),
                  ),
                  const SizedBox(height: 14),
                  PasswordField(
                    controller: _next,
                    label: 'Nouveau mot de passe',
                    autofillHints: const [AutofillHints.newPassword],
                    validator: (v) {
                      if ((v ?? '').length < 8) return '8 caractères minimum';
                      if (v == _current.text) return 'Doit être différent de l\'actuel';
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  PasswordField(
                    controller: _confirm,
                    label: 'Confirmer le nouveau mot de passe',
                    autofillHints: const [AutofillHints.newPassword],
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _save(),
                    validator: (v) => v != _next.text ? 'Les deux mots de passe ne correspondent pas' : null,
                  ),
                ],
              ),
            ),
          ),
          bottomNavigationBar: FormBottomBar(
            label: 'Modifier le mot de passe',
            busy: action.isRunning,
            onPressed: _save,
          ),
        ),
      ),
    );
  }
}
