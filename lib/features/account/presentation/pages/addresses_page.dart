import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/di/injection.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../cart/domain/entities/checkout.dart';
import '../bloc/collection_cubit.dart';
import 'address_form_page.dart';

/// Adresses de livraison ; l'adresse par défaut est proposée à la commande.
class AddressesPage extends StatelessWidget {
  const AddressesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(create: (_) => AddressBookCubit(sl())..load(), child: const _AddressesView());
  }
}

class _AddressesView extends StatelessWidget {
  const _AddressesView();

  Future<void> _edit(BuildContext context, [DeliveryAddress? address]) async {
    final cubit = context.read<AddressBookCubit>();
    final list = await Navigator.of(context).push<List<DeliveryAddress>>(
      MaterialPageRoute(
        builder: (_) => AddressFormPage(address: address, first: cubit.state.items.isEmpty),
      ),
    );
    if (list != null) cubit.replace(list);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AddressBookCubit, CollectionState<DeliveryAddress>>(
      listenWhen: (a, b) => b.error != null && a.error != b.error && b.items.isNotEmpty,
      listener: (context, state) => showSnack(context, state.error!, error: true),
      builder: (context, state) {
        final cubit = context.read<AddressBookCubit>();
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(title: const Text('Adresses de livraison')),
          floatingActionButton: state.items.isEmpty
              ? null
              : FloatingActionButton.extended(
                  backgroundColor: AppColors.orange,
                  foregroundColor: Colors.white,
                  onPressed: () => _edit(context),
                  icon: const Icon(Icons.add_location_alt_outlined),
                  label: const Text('Nouvelle adresse'),
                ),
          body: () {
            if (state.status.isFailure) return ErrorView(message: state.error ?? '', onRetry: cubit.load);
            if (!state.status.isSuccess) return const LoadingView();
            if (state.items.isEmpty) {
              return EmptyView(
                icon: Icons.location_on_outlined,
                title: 'Aucune adresse',
                message: 'Enregistrez votre adresse pour commander plus vite.',
                action: FilledButton.icon(
                  onPressed: () => _edit(context),
                  icon: const Icon(Icons.add_location_alt_outlined),
                  label: const Text('Ajouter une adresse'),
                ),
              );
            }
            return RefreshIndicator(
              onRefresh: cubit.load,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                itemCount: state.items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, i) => _AddressCard(
                  address: state.items[i],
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

enum _Action { setDefault, edit, delete }

IconData addressIcon(String label) {
  final l = label.toLowerCase();
  if (l.contains('maison') || l.contains('domicile')) return Icons.home_outlined;
  if (l.contains('bureau') || l.contains('travail')) return Icons.business_outlined;
  if (l.contains('garage') || l.contains('atelier')) return Icons.build_outlined;
  return Icons.location_on_outlined;
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({required this.address, required this.busy, required this.onEdit});

  final DeliveryAddress address;
  final bool busy;
  final VoidCallback onEdit;

  Future<void> _onAction(BuildContext context, _Action action) async {
    final cubit = context.read<AddressBookCubit>();
    switch (action) {
      case _Action.setDefault:
        await cubit.setDefault(address.id);
      case _Action.edit:
        onEdit();
      case _Action.delete:
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Supprimer « ${address.label} » ?'),
            content: Text(address.oneLine),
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
        if (ok == true) await cubit.delete(address.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = address;
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: a.isDefault ? AppColors.orange : AppColors.border, width: a.isDefault ? 1.5 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: a.isDefault ? AppColors.orangeSoft : AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(addressIcon(a.label), color: a.isDefault ? AppColors.orangeDark : AppColors.ink),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            a.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                          ),
                        ),
                        if (a.isDefault) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(20)),
                            child: const Text(
                              'Par défaut',
                              style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(a.oneLine),
                    Text('${a.recipient} · ${a.phone}', style: TextStyle(color: AppColors.muted, fontSize: 13)),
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
                  onSelected: (x) => _onAction(context, x),
                  itemBuilder: (_) => [
                    if (!a.isDefault) const PopupMenuItem(value: _Action.setDefault, child: Text('Définir par défaut')),
                    const PopupMenuItem(value: _Action.edit, child: Text('Modifier')),
                    PopupMenuItem(
                      value: _Action.delete,
                      child: Text('Supprimer', style: TextStyle(color: AppColors.danger)),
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
