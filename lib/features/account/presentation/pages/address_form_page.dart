import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/bloc/action_cubit.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../shared/device/contact_picker.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../cart/domain/entities/checkout.dart';
import '../../../location/domain/delivery_location.dart';
import '../../../location/domain/location_services.dart';
import '../../domain/entities/account_inputs.dart';
import '../../domain/repositories/account_repository.dart';
import '../widgets/account_widgets.dart';
import 'addresses_page.dart';

/// Ajout ou modification d'une adresse ; renvoie la liste à jour.
class AddressFormPage extends StatefulWidget {
  const AddressFormPage({super.key, this.address, this.first = false, this.recipient, this.phone});

  final DeliveryAddress? address;

  /// Valeurs proposées pour une nouvelle adresse (nom et numéro du client).
  final String? recipient;
  final String? phone;

  /// Première adresse : elle devient l'adresse par défaut.
  final bool first;

  @override
  State<AddressFormPage> createState() => _AddressFormPageState();
}

class _AddressFormPageState extends State<AddressFormPage> {
  static const _labels = ['Maison', 'Bureau', 'Garage'];

  final _form = GlobalKey<FormState>();
  final _repo = sl<AccountRepository>();
  final _action = ActionCubit<List<DeliveryAddress>>();

  late final _label = TextEditingController(text: widget.address?.label ?? 'Maison');
  late final _recipient = TextEditingController(text: widget.address?.recipient ?? widget.recipient);
  late final _phone = TextEditingController(text: widget.address?.phone ?? widget.phone);
  late final _city = TextEditingController(text: widget.address?.city ?? 'Abidjan');
  late final _areaText = TextEditingController(text: widget.address?.area);
  late final _details = TextEditingController(text: widget.address?.details);
  late String? _commune = widget.address?.area;
  late bool _isDefault = widget.address?.isDefault ?? widget.first;

  bool _locating = false;

  bool get _editing => widget.address != null;
  bool get _abidjan => _city.text.trim().toLowerCase() == 'abidjan';

  @override
  void initState() {
    super.initState();
    _city.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    for (final c in [_label, _recipient, _phone, _city, _areaText, _details]) {
      c.dispose();
    }
    _action.close();
    super.dispose();
  }

  /// Destinataire choisi dans le répertoire du téléphone (sélecteur natif).
  Future<void> _pickContact() async {
    final c = await sl<ContactPicker>().pick();
    if (c == null || !mounted) return;
    setState(() {
      if (c.name.isNotEmpty) _recipient.text = c.name;
      if (c.phone.isNotEmpty) _phone.text = c.phone;
    });
    if (c.phone.isEmpty) showSnack(context, 'Ce contact n\'a pas de numéro : saisissez-le.', error: true);
  }

  /// Commune déduite de la position du téléphone (Abidjan).
  Future<void> _useMyPosition() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final p = await sl<PositionProvider>().current();
      final commune = nearestCommune(p.lat, p.lng);
      if (!mounted) return;
      if (commune == null) {
        showSnack(context, 'Vous semblez hors d\'Abidjan : indiquez la ville et le quartier.', error: true);
      } else {
        _city.text = 'Abidjan';
        setState(() => _commune = commune.name);
        showSnack(context, 'Commune trouvée : ${commune.name}.');
      }
    } on AppException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final input = AddressInput(
      label: _label.text,
      recipient: _recipient.text,
      phone: _phone.text,
      city: _city.text,
      area: _abidjan ? _commune! : _areaText.text,
      details: _details.text,
      isDefault: _isDefault,
    );
    final ok = await _action.run(
      () => _editing ? _repo.updateAddress(widget.address!.id, input) : _repo.addAddress(input),
    );
    if (ok && mounted) Navigator.of(context).pop(_action.state.result);
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _action,
      child: BlocBuilder<ActionCubit<List<DeliveryAddress>>, ActionState<List<DeliveryAddress>>>(
        builder: (context, action) => Scaffold(
          appBar: AppBar(title: Text(_editing ? 'Modifier l\'adresse' : 'Nouvelle adresse')),
          body: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (action.error != null) ...[FormErrorBanner(action.error!), const SizedBox(height: 16)],
                const Text('Type d\'adresse', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                ValueListenableBuilder(
                  valueListenable: _label,
                  builder: (_, v, _) => Wrap(
                    spacing: 8,
                    children: [
                      for (final l in _labels)
                        ChoiceChip(
                          avatar: Icon(addressIcon(l), size: 18),
                          label: Text(l),
                          selected: v.text == l,
                          onSelected: (_) => _label.text = l,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _label,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Nom de l\'adresse',
                    hintText: 'Ex. Maison, Boutique Treichville',
                  ),
                  validator: (v) => Validators.required(v, 'Donnez un nom à cette adresse'),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Expanded(
                      child: Text('Qui reçoit la livraison ?', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    TextButton.icon(
                      onPressed: _pickContact,
                      icon: const Icon(Icons.contacts_outlined, size: 20),
                      label: const Text('Mes contacts'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                TextFormField(
                  controller: _recipient,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Nom du destinataire',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (v) => (v ?? '').trim().length < 2 ? 'Indiquez le nom du destinataire' : null,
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
                    helperText: 'Le livreur appelle ce numéro à l\'arrivée',
                  ),
                  validator: Validators.phone,
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Expanded(
                      child: Text('Où livrer ?', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    TextButton.icon(
                      onPressed: _locating ? null : _useMyPosition,
                      icon: _locating
                          ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.my_location_rounded, size: 20),
                      label: const Text('Ma position'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                TextFormField(
                  controller: _city,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Ville', prefixIcon: Icon(Icons.location_city_outlined)),
                  validator: (v) => (v ?? '').trim().length < 2 ? 'Indiquez la ville' : null,
                ),
                const SizedBox(height: 14),
                if (_abidjan)
                  PickerField(
                    label: 'Commune',
                    icon: Icons.map_outlined,
                    value: _commune,
                    options: [for (final c in abidjanCommunes) c.name],
                    validator: (v) => Validators.required(v, 'Choisissez la commune'),
                    onChanged: (c) => setState(() => _commune = c),
                  )
                else
                  TextFormField(
                    controller: _areaText,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Quartier', prefixIcon: Icon(Icons.map_outlined)),
                    validator: (v) => (v ?? '').trim().length < 2 ? 'Indiquez le quartier' : null,
                  ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _details,
                  textCapitalization: TextCapitalization.sentences,
                  minLines: 2,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Repères (facultatif)',
                    hintText: 'Quartier, rue, « en face de la pharmacie »…',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _isDefault,
                  onChanged: widget.address?.isDefault == true ? null : (v) => setState(() => _isDefault = v),
                  title: const Text('Adresse par défaut'),
                  subtitle: Text('Proposée en premier à la commande', style: TextStyle(color: AppColors.muted)),
                ),
              ],
            ),
          ),
          bottomNavigationBar: FormBottomBar(
            label: _editing ? 'Enregistrer' : 'Ajouter l\'adresse',
            busy: action.isRunning,
            onPressed: _save,
          ),
        ),
      ),
    );
  }
}
