import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/config/features.dart';
import '../../../../core/di/injection.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../../../shared/widgets/brand_mark.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../domain/entities/profile.dart';
import '../bloc/collection_cubit.dart';
import '../widgets/account_widgets.dart';
import '../../../catalogue/presentation/vin/bloc/vin_cubit.dart' show VinMatch;
import 'vehicle_form_page.dart';

/// Mon garage : véhicules du client ; le véhicule par défaut filtre les pièces compatibles.
class GaragePage extends StatelessWidget {
  const GaragePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(create: (_) => GarageCubit(sl())..load(), child: const _GarageView());
  }
}

class _GarageView extends StatelessWidget {
  const _GarageView();

  Future<void> _edit(BuildContext context, [Vehicle? vehicle]) async {
    final cubit = context.read<GarageCubit>();
    final list = await Navigator.of(context).push<List<Vehicle>>(
      MaterialPageRoute(
        builder: (_) => VehicleFormPage(vehicle: vehicle, first: cubit.state.items.isEmpty),
      ),
    );
    if (list != null) cubit.replace(list);
  }

  /// Ajout par VIN : le véhicule reconnu est enregistré, le garage se recharge,
  /// puis la recherche s'ouvre sur ses pièces compatibles.
  Future<void> _byVin(BuildContext context) async {
    final cubit = context.read<GarageCubit>();
    final match = await context.push<VinMatch>(Routes.vinForGarage);
    if (match == null || cubit.isClosed) return;
    await cubit.load();
    if (context.mounted) await context.push(Routes.searchFor(match.query));
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<GarageCubit, CollectionState<Vehicle>>(
      listenWhen: (a, b) => b.error != null && a.error != b.error && b.items.isNotEmpty,
      listener: (context, state) => showSnack(context, state.error!, error: true),
      builder: (context, state) {
        final cubit = context.read<GarageCubit>();
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: const Text('Mon garage'),
            actions: [
              if (Features.vinSearch && state.items.isNotEmpty)
                TextButton.icon(
                  onPressed: () => _byVin(context),
                  icon: const Icon(Icons.pin_outlined),
                  label: const Text('Par VIN'),
                ),
            ],
          ),
          floatingActionButton: state.items.isEmpty
              ? null
              : FloatingActionButton.extended(
                  backgroundColor: AppColors.orange,
                  foregroundColor: Colors.white,
                  onPressed: () => _edit(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Ajouter un véhicule'),
                ),
          body: () {
            if (state.status.isFailure) return ErrorView(message: state.error ?? '', onRetry: cubit.load);
            if (!state.status.isSuccess) return const LoadingView();
            if (state.items.isEmpty) {
              return EmptyView(
                icon: Icons.directions_car_outlined,
                title: 'Ajoutez votre véhicule',
                message: 'Nous vous montrerons les pièces compatibles et éviterons les erreurs de commande.',
                action: Features.vinSearch
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FilledButton.icon(
                            onPressed: () => _byVin(context),
                            icon: const Icon(Icons.pin_outlined),
                            label: const Text('Ajouter avec mon VIN'),
                          ),
                          const SizedBox(height: 8),
                          TextButton(onPressed: () => _edit(context), child: const Text('Choisir marque et modèle')),
                        ],
                      )
                    : FilledButton.icon(
                        onPressed: () => _edit(context),
                        icon: const Icon(Icons.add),
                        label: const Text('Ajouter mon véhicule'),
                      ),
              );
            }
            return RefreshIndicator(
              onRefresh: cubit.load,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                itemCount: state.items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, i) => _VehicleCard(
                  vehicle: state.items[i],
                  busy: state.busyId == state.items[i].id,
                  onEdit: () => _edit(context, state.items[i]),
                ),
              ),
            );
          }(),
        );
      },
    );
  }
}

enum _Action { parts, setDefault, edit, delete }

class _VehicleCard extends StatelessWidget {
  const _VehicleCard({required this.vehicle, required this.busy, required this.onEdit});

  final Vehicle vehicle;
  final bool busy;
  final VoidCallback onEdit;

  bool get _inCatalogue => vehicle.vehicleModelId != null && vehicle.brandId != null;

  Future<void> _onAction(BuildContext context, _Action action) async {
    final cubit = context.read<GarageCubit>();
    switch (action) {
      case _Action.parts:
        context.go(Routes.catalogueModel(vehicle.brandId!, vehicle.vehicleModelId!));
      case _Action.setDefault:
        await cubit.setDefault(vehicle.id);
      case _Action.edit:
        onEdit();
      case _Action.delete:
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Retirer ${vehicleDisplayTitle(vehicle)} ?'),
            content: const Text('Le véhicule et ses photos seront supprimés de votre garage.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Retirer'),
              ),
            ],
          ),
        );
        if (ok == true) await cubit.delete(vehicle.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = vehicle;
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: v.isDefault ? AppColors.orange : AppColors.border, width: v.isDefault ? 1.5 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 84,
                  height: 64,
                  child: v.thumbnailUrl != null
                      ? AppNetworkImage(v.thumbnailUrl, placeholderIcon: Icons.directions_car_outlined)
                      : ColoredBox(
                          color: AppColors.background,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: BrandMark(name: v.brandName, size: 36),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (v.isDefault)
                      Padding(
                        padding: EdgeInsets.only(bottom: 2),
                        child: Text(
                          'PAR DÉFAUT',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.orangeDark,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    Text(
                      vehicleDisplayTitle(v),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    if (v.nickname?.isNotEmpty == true)
                      Text(
                        '${brandDisplayName(v.brandName)} ${v.modelName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    if (v.details.isNotEmpty)
                      Text(
                        v.details,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: AppColors.muted, fontSize: 13),
                      ),
                  ],
                ),
              ),
              if (busy)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                )
              else
                PopupMenuButton<_Action>(
                  tooltip: 'Actions',
                  onSelected: (a) => _onAction(context, a),
                  itemBuilder: (_) => [
                    if (_inCatalogue)
                      const PopupMenuItem(value: _Action.parts, child: Text('Voir les pièces compatibles')),
                    if (!v.isDefault) const PopupMenuItem(value: _Action.setDefault, child: Text('Définir par défaut')),
                    const PopupMenuItem(value: _Action.edit, child: Text('Modifier')),
                    PopupMenuItem(
                      value: _Action.delete,
                      child: Text('Retirer du garage', style: TextStyle(color: AppColors.danger)),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
