import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/bloc/action_cubit.dart';
import '../../../../core/di/injection.dart';
import '../../../../shared/widgets/brand_mark.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../domain/entities/account_inputs.dart';
import '../../domain/entities/profile.dart';
import '../../domain/repositories/account_repository.dart';
import '../widgets/account_widgets.dart';

/// Ajout ou modification d'un véhicule ; renvoie la liste à jour du garage.
class VehicleFormPage extends StatefulWidget {
  const VehicleFormPage({super.key, this.vehicle, this.first = false});

  final Vehicle? vehicle;

  /// Premier véhicule du garage : il devient le véhicule par défaut.
  final bool first;

  @override
  State<VehicleFormPage> createState() => _VehicleFormPageState();
}

class _VehicleFormPageState extends State<VehicleFormPage> {
  final _form = GlobalKey<FormState>();
  final _repo = sl<AccountRepository>();
  final _action = ActionCubit<List<Vehicle>>();
  late Future<List<VehicleBrandOption>> _options = _repo.vehicleOptions();

  late final _customBrand = TextEditingController(
    text: widget.vehicle?.isCustom == true ? widget.vehicle!.brandName : null,
  );
  late final _customModel = TextEditingController(
    text: widget.vehicle?.isCustom == true ? widget.vehicle!.modelName : null,
  );
  late final _engine = TextEditingController(text: widget.vehicle?.engine);
  late final _plate = TextEditingController(text: widget.vehicle?.plate);
  late final _vin = TextEditingController(text: widget.vehicle?.vin);
  late final _nickname = TextEditingController(text: widget.vehicle?.nickname);

  late bool _custom = widget.vehicle?.isCustom ?? false;
  late String? _brandId = widget.vehicle?.brandId;
  late String? _modelId = widget.vehicle?.vehicleModelId;
  late int? _year = widget.vehicle?.year;
  late bool _isDefault = widget.vehicle?.isDefault ?? widget.first;

  bool get _editing => widget.vehicle != null;

  @override
  void dispose() {
    for (final c in [_customBrand, _customModel, _engine, _plate, _vin, _nickname]) {
      c.dispose();
    }
    _action.close();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final input = VehicleInput(
      vehicleModelId: _custom ? null : _modelId,
      customBrand: _custom ? _customBrand.text : null,
      customModel: _custom ? _customModel.text : null,
      year: _year,
      engine: _engine.text,
      plate: _plate.text,
      vin: _vin.text,
      nickname: _nickname.text,
      isDefault: _isDefault,
    );
    final ok = await _action.run(
      () => _editing ? _repo.updateVehicle(widget.vehicle!.id, input) : _repo.addVehicle(input),
    );
    if (ok && mounted) Navigator.of(context).pop(_action.state.result);
  }

  @override
  Widget build(BuildContext context) {
    final years = [for (var y = DateTime.now().year + 1; y >= 1980; y--) '$y'];
    return BlocProvider.value(
      value: _action,
      child: BlocBuilder<ActionCubit<List<Vehicle>>, ActionState<List<Vehicle>>>(
        builder: (context, action) => Scaffold(
          appBar: AppBar(title: Text(_editing ? 'Modifier le véhicule' : 'Ajouter un véhicule')),
          body: FutureBuilder<List<VehicleBrandOption>>(
            future: _options,
            builder: (context, snap) {
              if (snap.hasError) {
                return ErrorView(
                  message: 'Liste des marques indisponible.',
                  onRetry: () => setState(() => _options = _repo.vehicleOptions()),
                );
              }
              final brands = snap.data;
              if (brands == null) return const LoadingView();
              final brand = brands.where((b) => b.id == _brandId).firstOrNull;
              final model = brand?.models.where((m) => m.id == _modelId).firstOrNull;
              return Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (action.error != null) ...[FormErrorBanner(action.error!), const SizedBox(height: 16)],
                    if (!_custom) ...[
                      PickerField(
                        label: 'Marque',
                        icon: Icons.directions_car_outlined,
                        value: brand == null ? null : brandDisplayName(brand.name),
                        options: [for (final b in brands) brandDisplayName(b.name)],
                        validator: (v) => Validators.required(v, 'Choisissez la marque'),
                        onChanged: (name) => setState(() {
                          final picked = brands.firstWhere((b) => brandDisplayName(b.name) == name);
                          if (picked.id != _brandId) _modelId = null;
                          _brandId = picked.id;
                        }),
                      ),
                      const SizedBox(height: 14),
                      PickerField(
                        label: 'Modèle',
                        icon: Icons.category_outlined,
                        enabled: brand != null,
                        value: model?.name,
                        options: [for (final m in brand?.models ?? const <({String id, String name})>[]) m.name],
                        validator: (v) => Validators.required(v, 'Choisissez le modèle'),
                        onChanged: (name) =>
                            setState(() => _modelId = brand!.models.firstWhere((m) => m.name == name).id),
                      ),
                    ] else ...[
                      TextFormField(
                        controller: _customBrand,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Marque',
                          prefixIcon: Icon(Icons.directions_car_outlined),
                        ),
                        validator: (v) => Validators.required(v, 'Indiquez la marque'),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _customModel,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Modèle',
                          prefixIcon: Icon(Icons.category_outlined),
                        ),
                        validator: (v) => Validators.required(v, 'Indiquez le modèle'),
                      ),
                    ],
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => setState(() => _custom = !_custom),
                        child: Text(
                          _custom ? 'Choisir dans la liste des marques' : 'Mon véhicule n\'est pas dans la liste',
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    PickerField(
                      label: 'Année (facultatif)',
                      icon: Icons.event_outlined,
                      value: _year?.toString(),
                      options: years,
                      onChanged: (y) => setState(() => _year = int.parse(y)),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _engine,
                      decoration: const InputDecoration(
                        labelText: 'Motorisation (facultatif)',
                        hintText: 'Ex. 1.5 Turbo, 2.0 diesel',
                        prefixIcon: Icon(Icons.settings_outlined),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _plate,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Immatriculation (facultatif)',
                        prefixIcon: Icon(Icons.pin_outlined),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _vin,
                      textCapitalization: TextCapitalization.characters,
                      autocorrect: false,
                      maxLength: 17,
                      decoration: const InputDecoration(
                        labelText: 'N° de châssis / VIN (facultatif)',
                        helperText: 'Champ « E » de la carte grise : pièce exacte garantie',
                        prefixIcon: Icon(Icons.qr_code_2),
                      ),
                      validator: (v) {
                        final t = (v ?? '').trim();
                        return t.isEmpty || t.length == 17 ? null : 'Le VIN compte 17 caractères';
                      },
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _nickname,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Surnom (facultatif)',
                        hintText: 'Ex. Taxi n°2, Voiture de Awa',
                        prefixIcon: Icon(Icons.label_outline),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _isDefault,
                      onChanged: widget.vehicle?.isDefault == true ? null : (v) => setState(() => _isDefault = v),
                      title: const Text('Véhicule par défaut'),
                      subtitle: const Text('Utilisé pour vous proposer les pièces compatibles'),
                    ),
                  ],
                ),
              );
            },
          ),
          bottomNavigationBar: FormBottomBar(
            label: _editing ? 'Enregistrer' : 'Ajouter au garage',
            busy: action.isRunning,
            onPressed: _save,
          ),
        ),
      ),
    );
  }
}
