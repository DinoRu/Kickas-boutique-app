import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/bloc/action_cubit.dart';
import '../../../../core/di/injection.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../domain/entities/account_inputs.dart';
import '../../domain/entities/profile.dart';
import '../../domain/repositories/account_repository.dart';
import '../bloc/account_cubit.dart';
import '../widgets/account_widgets.dart';

/// Nom, téléphone, e-mail et adresse de facturation.
class PersonalInfoPage extends StatelessWidget {
  const PersonalInfoPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => AccountCubit(sl())..load()),
        BlocProvider(create: (_) => ActionCubit<Profile>()),
      ],
      child: Scaffold(
        appBar: AppBar(title: const Text('Informations personnelles')),
        body: BlocBuilder<AccountCubit, AccountState>(
          buildWhen: (a, b) => a.profile == null && b.profile != null || a.status != b.status,
          builder: (context, state) {
            if (state.status.isFailure) {
              return ErrorView(message: state.error ?? '', onRetry: context.read<AccountCubit>().load);
            }
            final profile = state.profile;
            return profile == null ? const LoadingView() : _Form(profile: profile);
          },
        ),
      ),
    );
  }
}

class _Form extends StatefulWidget {
  const _Form({required this.profile});

  final Profile profile;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile.fullName);
  late final _phone = TextEditingController(text: widget.profile.phone);
  late final _email = TextEditingController(text: widget.profile.email);
  late final _address = TextEditingController(text: widget.profile.address);

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _address]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final repo = sl<AccountRepository>();
    final update = ProfileUpdate(fullName: _name.text, phone: _phone.text, email: _email.text, address: _address.text);
    final ok = await context.read<ActionCubit<Profile>>().run(() => repo.updateProfile(update));
    if (ok && mounted) {
      showSnack(context, 'Informations enregistrées');
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final action = context.watch<ActionCubit<Profile>>().state;
    return Column(
      children: [
        Expanded(
          child: Form(
            key: _form,
            child: AutofillGroup(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (action.error != null) ...[FormErrorBanner(action.error!), const SizedBox(height: 16)],
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    autofillHints: const [AutofillHints.name],
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Nom complet', prefixIcon: Icon(Icons.person_outline)),
                    validator: (v) => Validators.required(v, 'Indiquez votre nom'),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    autofillHints: const [AutofillHints.telephoneNumber],
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Téléphone',
                      prefixIcon: Icon(Icons.phone_outlined),
                      helperText: 'Utilisé par le livreur pour vous joindre',
                    ),
                    validator: Validators.phone,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'E-mail (facultatif)',
                      prefixIcon: Icon(Icons.mail_outline),
                      helperText: 'Pour recevoir vos factures',
                    ),
                    validator: Validators.email,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _address,
                    textCapitalization: TextCapitalization.sentences,
                    autofillHints: const [AutofillHints.fullStreetAddress],
                    maxLines: 2,
                    minLines: 1,
                    decoration: const InputDecoration(
                      labelText: 'Adresse de facturation (facultatif)',
                      prefixIcon: Icon(Icons.home_work_outlined),
                    ),
                  ),
                  const SizedBox(height: 22),
                  _ReadOnly(label: 'Identifiant de connexion', value: widget.profile.username),
                  if (widget.profile.clientName.isNotEmpty && widget.profile.clientName != widget.profile.fullName)
                    _ReadOnly(label: 'Fiche client', value: widget.profile.clientName),
                ],
              ),
            ),
          ),
        ),
        FormBottomBar(label: 'Enregistrer', busy: action.isRunning, onPressed: _save),
      ],
    );
  }
}

class _ReadOnly extends StatelessWidget {
  const _ReadOnly({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: TextStyle(color: AppColors.muted)),
          ),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
