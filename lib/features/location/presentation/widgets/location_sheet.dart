import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../domain/delivery_location.dart';
import '../bloc/location_cubit.dart';

/// « Où livrer ? » : position du téléphone, adresses du compte ou commune d'Abidjan.
Future<void> showLocationSheet(BuildContext context) {
  final cubit = context.read<LocationCubit>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => BlocProvider.value(
      value: cubit,
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (context, controller) => _LocationSheet(controller: controller),
      ),
    ),
  );
}

class _LocationSheet extends StatelessWidget {
  const _LocationSheet({required this.controller});

  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<LocationCubit, LocationState>(
      listenWhen: (a, b) => b.error != null && a.error != b.error,
      listener: (context, s) => showSnack(context, s.error!, error: true),
      builder: (context, s) {
        final cubit = context.read<LocationCubit>();
        final current = s.location;
        void pick(Future<void> Function() action) async {
          await action();
          if (context.mounted && cubit.state.error == null) Navigator.of(context).pop();
        }

        return ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            const Text('Où livrer ?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              'Délais, frais et points de retrait sont calculés pour ce lieu.',
              style: TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            Material(
              color: AppColors.proSoft,
              borderRadius: BorderRadius.circular(14),
              child: ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: s.locating
                    ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2.5))
                    : Icon(Icons.my_location, color: AppColors.pro),
                title: Text(
                  'Utiliser ma position',
                  style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.pro),
                ),
                subtitle: const Text('Trouve votre commune automatiquement'),
                onTap: s.locating ? null : () => pick(cubit.useDevicePosition),
              ),
            ),
            if (s.addresses.isNotEmpty) ...[
              const _Title('Mes adresses'),
              for (final a in s.addresses)
                _Option(
                  icon: a.isDefault ? Icons.home_outlined : Icons.place_outlined,
                  title: a.label,
                  subtitle: a.oneLine,
                  selected: current?.source == LocationSource.address && current?.addressId == a.id,
                  onTap: () => pick(() => cubit.chooseAddress(a)),
                ),
            ],
            const _Title('Communes d\'Abidjan'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in abidjanCommunes)
                  ChoiceChip(
                    label: Text(c.name),
                    selected: current != null && current.source != LocationSource.address && current.area == c.name,
                    onSelected: (_) => pick(() => cubit.chooseCommune(c.name)),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 8),
    child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
  );
}

class _Option extends StatelessWidget {
  const _Option({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? AppColors.orangeSoft : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? AppColors.orange : AppColors.border, width: selected ? 2 : 1),
        ),
        child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          leading: Icon(icon, color: selected ? AppColors.orangeDark : AppColors.inkSoft),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: selected ? const Icon(Icons.check_circle, color: AppColors.orange) : null,
          onTap: onTap,
        ),
      ),
    );
  }
}
