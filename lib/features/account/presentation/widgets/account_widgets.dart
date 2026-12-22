import 'package:material_ui/material_ui.dart';

export '../../../../shared/widgets/soft_card.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../../../shared/widgets/brand_mark.dart';
import '../../domain/entities/profile.dart';

/// Groupe de lignes sous un titre (« Mes achats », « Sécurité »…).
class AccountSection extends StatelessWidget {
  const AccountSection({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Semantics(
            header: true,
            child: Text(
              title.toUpperCase(),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: AppColors.muted),
            ),
          ),
        ),
        Material(
          color: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: AppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) Divider(height: 1, indent: 64, color: AppColors.border),
                children[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Ligne d'un groupe : icône teintée, libellé, précision, pastille éventuelle.
class AccountTile extends StatelessWidget {
  const AccountTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.badge,
    this.onTap,
    this._color,
    this._tint,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  /// Nombre à signaler (messages non lus, commandes en cours) ; masqué à 0.
  final int? badge;
  final VoidCallback? onTap;
  final Color? _color;
  final Color? _tint;
  Color get color => _color ?? AppColors.ink;
  Color get tint => _tint ?? AppColors.surfaceAlt;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, size: 20, color: color),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: color),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                        ),
                      ),
                  ],
                ),
              ),
              if (badge != null && badge! > 0)
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(20)),
                  child: Text(
                    '${badge!}',
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
              trailing ?? (onTap != null ? Icon(Icons.chevron_right, color: AppColors.muted) : const SizedBox()),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bouton principal fixé en bas d'un formulaire, au-dessus du clavier.
class FormBottomBar extends StatelessWidget {
  const FormBottomBar({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.danger = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            backgroundColor: danger ? AppColors.danger : null,
          ),
          onPressed: busy ? null : onPressed,
          child: busy
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                )
              : Text(label),
        ),
      ),
    );
  }
}

/// Champs de formulaire : validations communes.
abstract final class Validators {
  static String? required(String? v, [String message = 'Champ obligatoire']) =>
      v == null || v.trim().isEmpty ? message : null;

  static String? phone(String? v) {
    final digits = (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 'Téléphone obligatoire';
    return digits.length < 8 ? 'Numéro incomplet' : null;
  }

  static String? email(String? v) {
    if (v == null || v.trim().isEmpty) return null;
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim()) ? null : 'Adresse e-mail invalide';
  }
}

/// Mot de passe avec bouton afficher / masquer.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    this.validator,
    this.autofillHints = const [AutofillHints.password],
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final FormFieldValidator<String>? validator;
  final Iterable<String> autofillHints;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  var _hidden = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _hidden,
      autocorrect: false,
      enableSuggestions: false,
      autofillHints: widget.autofillHints,
      textInputAction: widget.textInputAction,
      onFieldSubmitted: widget.onSubmitted,
      validator: widget.validator,
      decoration: InputDecoration(
        labelText: widget.label,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          tooltip: _hidden ? 'Afficher le mot de passe' : 'Masquer le mot de passe',
          icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
          onPressed: () => setState(() => _hidden = !_hidden),
        ),
      ),
    );
  }
}

/// Bandeau d'erreur renvoyée par le serveur, en tête de formulaire.
class FormErrorBanner extends StatelessWidget {
  const FormErrorBanner(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.dangerSoft,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.dangerBorder),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline, color: AppColors.danger, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Champ qui ouvre une liste à rechercher (marque, modèle, commune).
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.icon,
    this.enabled = true,
    this.validator,
  });

  final String label;
  final String? value;
  final List<String> options;
  final ValueChanged<String> onChanged;
  final IconData? icon;
  final bool enabled;
  final FormFieldValidator<String>? validator;

  Future<void> _open(BuildContext context) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _PickerSheet(title: label, options: options, selected: value),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    return FormField<String>(
      initialValue: value,
      validator: (_) => validator?.call(value),
      builder: (field) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: enabled ? () => _open(context) : null,
        child: InputDecorator(
          isEmpty: value == null,
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: icon == null ? null : Icon(icon),
            suffixIcon: const Icon(Icons.expand_more),
            enabled: enabled,
            errorText: field.errorText,
          ),
          child: value == null ? null : Text(value!, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    );
  }
}

class _PickerSheet extends StatefulWidget {
  const _PickerSheet({required this.title, required this.options, this.selected});

  final String title;
  final List<String> options;
  final String? selected;

  @override
  State<_PickerSheet> createState() => _PickerSheetState();
}

class _PickerSheetState extends State<_PickerSheet> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final options = q.isEmpty ? widget.options : widget.options.where((o) => o.toLowerCase().contains(q)).toList();
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.75,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(widget.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
          if (widget.options.length > 8)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                autofocus: false,
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(
                  hintText: 'Rechercher',
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                ),
              ),
            ),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom + 16),
              itemCount: options.length,
              itemBuilder: (_, i) => ListTile(
                title: Text(options[i]),
                trailing: options[i] == widget.selected ? Icon(Icons.check, color: AppColors.green) : null,
                onTap: () => Navigator.pop(context, options[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// « Chery Tiggo 2 » (marque en casse normale), ou le surnom donné au véhicule.
String vehicleDisplayTitle(Vehicle v) =>
    v.nickname?.isNotEmpty == true ? v.nickname! : '${brandDisplayName(v.brandName)} ${v.modelName}'.trim();

/// Photo de profil ronde, ou l'initiale sur fond orange.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.profile, this.size = 44, this.busy = false});

  final Profile profile;
  final double size;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final initial = (profile.fullName.isNotEmpty ? profile.fullName : profile.clientName).characters.firstOrNull ?? '?';
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: busy
            ? ColoredBox(
                color: AppColors.surfaceAlt,
                child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
              )
            : profile.avatarUrl != null
            ? AppNetworkImage(profile.avatarUrl, placeholderIcon: Icons.person)
            : ColoredBox(
                color: AppColors.orangeSoft,
                child: Center(
                  child: Text(
                    initial.toUpperCase(),
                    style: TextStyle(color: AppColors.orangeDark, fontSize: size * 0.42, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
      ),
    );
  }
}
