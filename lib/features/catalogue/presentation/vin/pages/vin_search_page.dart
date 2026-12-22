import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/router/routes.dart';
import '../../../../../app/theme/app_colors.dart';
import '../../../../../core/di/injection.dart';
import '../../../../../shared/support/support_links.dart';
import '../../../../../shared/widgets/app_network_image.dart';
import '../../../../../shared/widgets/brand_mark.dart';
import '../../../../../shared/widgets/soft_card.dart';
import '../../../../../shared/widgets/state_views.dart';
import '../../../domain/entities/catalogue_facets.dart';
import '../../../domain/entities/vin_lookup.dart';
import '../../browse/widgets/browse_widgets.dart';
import '../bloc/vin_cubit.dart';

/// Recherche par VIN : le client saisit son n° de châssis, Kickas reconnaît la marque et l'année,
/// il touche son modèle, et la recherche s'ouvre sur les pièces compatibles (modèle + année).
class VinSearchPage extends StatelessWidget {
  const VinSearchPage({super.key, this.returnMatch = false});

  /// Ouvert depuis le garage : le véhicule reconnu est renvoyé à l'écran appelant
  /// (qui se recharge puis ouvre les pièces) au lieu d'ouvrir la recherche ici.
  final bool returnMatch;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => VinCubit(sl(), sl(), sl()),
      child: _VinView(returnMatch: returnMatch),
    );
  }
}

class _VinView extends StatefulWidget {
  const _VinView({required this.returnMatch});

  final bool returnMatch;

  @override
  State<_VinView> createState() => _VinViewState();
}

class _VinViewState extends State<_VinView> {
  final _field = TextEditingController();

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    context.read<VinCubit>().lookup();
  }

  Future<void> _scan() async {
    FocusScope.of(context).unfocus();
    final cubit = context.read<VinCubit>();
    final camera = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded),
              title: const Text('Prendre une photo'),
              subtitle: const Text('Champ E de la carte grise ou plaque VIN, de près'),
              onTap: () => Navigator.pop(context, true),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Choisir dans mes photos'),
              subtitle: const Text('Une photo de la carte grise déjà prise'),
              onTap: () => Navigator.pop(context, false),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (camera != null) await cubit.scan(camera: camera);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<VinCubit, VinState>(
      listenWhen: (a, b) => a.text != b.text || (b.match != null && a.match != b.match),
      listener: (context, state) {
        // VIN lu sur une photo : il apparaît dans le champ.
        if (_field.text != state.text) {
          _field.value = TextEditingValue(
            text: state.text,
            selection: TextSelection.collapsed(offset: state.text.length),
          );
        }
        final m = state.match;
        if (m == null) return;
        showSnack(context, m.saved ? '${m.label} enregistré dans votre garage' : m.label);
        if (widget.returnMatch) {
          context.pop(m);
        } else {
          context.pushReplacement(Routes.searchFor(m.query));
        }
      },
      builder: (context, state) {
        final cubit = context.read<VinCubit>();
        final r = state.result;
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(title: const Text('Recherche par VIN')),
          body: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
            children: [
              SoftCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Trouvez les pièces exactes de votre véhicule',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Le VIN (17 caractères) est au champ E de la carte grise, '
                      'ou sur la plaque en bas du pare-brise.',
                      style: TextStyle(color: AppColors.muted, height: 1.35),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                      onPressed: state.scanning || state.loading ? null : _scan,
                      icon: state.scanning
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2))
                          : const Icon(Icons.document_scanner_rounded),
                      label: Text(state.scanning ? 'Lecture de la photo…' : 'Scanner mon VIN'),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        'ou saisissez-le',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.muted, fontSize: 13),
                      ),
                    ),
                    TextField(
                      controller: _field,
                      textCapitalization: TextCapitalization.characters,
                      textInputAction: TextInputAction.search,
                      autocorrect: false,
                      enableSuggestions: false,
                      maxLength: 17,
                      inputFormatters: [_VinFormatter()],
                      onChanged: cubit.setText,
                      onSubmitted: (_) => _submit(),
                      // 17 caractères visibles en entier, même avec le bouton « Effacer ».
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                      decoration: InputDecoration(
                        hintText: 'Ex. LGXCE4CB2P0123456',
                        hintStyle: const TextStyle(letterSpacing: 0.4, fontWeight: FontWeight.w400, fontSize: 15),
                        counterText: '${state.text.length}/17',
                        helperText: state.fromPhoto ? 'Lu sur la photo : comparez-le à votre carte grise.' : null,
                        helperMaxLines: 2,
                        errorText: state.error,
                        errorMaxLines: 3,
                        filled: true,
                        fillColor: AppColors.background,
                        prefixIcon: const Icon(Icons.pin_outlined),
                        suffixIcon: state.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Effacer',
                                icon: Icon(Icons.cancel_rounded, color: AppColors.muted),
                                onPressed: () {
                                  _field.clear();
                                  cubit.setText('');
                                },
                              ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    if (state.candidates.isNotEmpty) _Candidates(vins: state.candidates),
                    const SizedBox(height: 6),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                      onPressed: state.complete && !state.loading ? _submit : null,
                      icon: state.loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                            )
                          : const Icon(Icons.search_rounded),
                      label: const Text('Identifier mon véhicule'),
                    ),
                  ],
                ),
              ),
              if (r != null && r.valid) ...[const SizedBox(height: 12), _Result(result: r, state: state)],
              const SizedBox(height: 12),
              SoftCard(
                child: PlainRow(
                  leading: RowThumb(
                    color: AppColors.greenSoft,
                    child: Icon(Icons.support_agent_rounded, color: AppColors.green),
                  ),
                  title: 'Besoin d\'aide ?',
                  subtitle: 'Envoyez votre VIN ou une photo de la carte grise à Allô Kickas',
                  divider: false,
                  onTap: () => openExternal(context, supportWhatsApp(vinHelpMessage(state.text))),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// D'où vient la reconnaissance d'un modèle, en mots simples.
String suggestionReason(VinSuggestion s) => switch (s.confidence) {
  'verified' => 'Modèle reconnu par Kickas',
  'exact' => 'Ce véhicule est déjà connu de Kickas',
  _ => s.vins > 1 ? 'Reconnu grâce à ${s.vins} véhicules au même code' : 'Reconnu grâce à un véhicule au même code',
};

/// Modèle reconnu grâce à la table VIN Kickas : le client confirme d'un geste.
class _Suggested extends StatelessWidget {
  const _Suggested({required this.result, required this.model, required this.saving});

  final VinLookup result;
  final FacetModel model;
  final bool saving;

  @override
  Widget build(BuildContext context) {
    final s = result.suggestion!;
    final name = [brandDisplayName(result.brandName ?? ''), model.name].join(' ').trim();
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: AppColors.green, width: 1.6),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome_rounded, size: 18, color: AppColors.green),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    suggestionReason(s),
                    style: TextStyle(color: AppColors.green, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 96,
                    height: 72,
                    child: ColoredBox(
                      color: AppColors.background,
                      child: AppNetworkImage(model.thumbnailUrl, placeholderIcon: Icons.directions_car_outlined),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Votre véhicule', style: TextStyle(color: AppColors.muted)),
                      Text(name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                      Text(
                        model.productCount > 0 ? partsCount(model.productCount) : 'Pièces bientôt disponibles',
                        style: TextStyle(color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              onPressed: saving ? null : () => context.read<VinCubit>().choose(model),
              icon: const Icon(Icons.check_rounded),
              label: const Text('Oui, c\'est mon véhicule'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Plusieurs numéros lus sur la photo : le client touche le sien.
class _Candidates extends StatelessWidget {
  const _Candidates({required this.vins});

  final List<String> vins;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<VinCubit>();
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Plusieurs numéros lus sur la photo. Lequel est votre VIN ?',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          for (final v in vins)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  alignment: Alignment.centerLeft,
                ),
                onPressed: () => cubit.pickCandidate(v),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    v,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.4,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Message WhatsApp prêt à envoyer avec le VIN saisi.
String vinHelpMessage(String vin) => vin.isEmpty
    ? 'Bonjour Kickas, je cherche des pièces pour mon véhicule. Je vous envoie une photo de ma carte grise.'
    : 'Bonjour Kickas, je cherche des pièces pour mon véhicule. Mon VIN : $vin';

class _Result extends StatelessWidget {
  const _Result({required this.result, required this.state});

  final VinLookup result;
  final VinState state;

  @override
  Widget build(BuildContext context) {
    final r = result;
    final cubit = context.read<VinCubit>();
    // Constructeur seulement s'il apporte une information (« Toyota (Thaïlande) », pas « Toyota »).
    final maker = r.manufacturer?.toLowerCase() == r.brandName?.toLowerCase() ? null : r.manufacturer;
    final origin = [?maker, ?r.country].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SoftCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  RowThumb(
                    width: 52,
                    height: 52,
                    child: r.brandName != null
                        ? BrandMark(name: r.brandName!, size: 32)
                        : Icon(Icons.help_outline_rounded, color: AppColors.muted),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.brandName != null ? brandDisplayName(r.brandName!) : 'Constructeur non reconnu',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                        ),
                        if (origin.isNotEmpty)
                          Text(
                            origin,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: AppColors.muted),
                          ),
                      ],
                    ),
                  ),
                  if (r.brandFound) Icon(Icons.verified_rounded, color: AppColors.green),
                ],
              ),
              if (r.years.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  r.years.length > 1 ? 'Année modèle : laquelle ?' : 'Année modèle',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final y in r.years)
                      ChoiceChip(label: Text('$y'), selected: state.year == y, onSelected: (_) => cubit.setYear(y)),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (!r.brandFound)
          SoftCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  r.brandName != null
                      ? '${brandDisplayName(r.brandName!)} n\'est pas encore au catalogue Kickas.'
                      : 'Nous ne reconnaissons pas encore ce constructeur (code ${r.wmi ?? '—'}).',
                  style: const TextStyle(height: 1.35),
                ),
                const SizedBox(height: 4),
                Text(
                  'Un conseiller trouve la pièce avec votre VIN.',
                  style: TextStyle(color: AppColors.muted, height: 1.35),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => openExternal(context, supportWhatsApp(vinHelpMessage(r.vin))),
                  icon: const Icon(Icons.chat_rounded),
                  label: const Text('Envoyer mon VIN à Allô Kickas'),
                ),
                const SizedBox(height: 6),
                OutlinedButton(
                  onPressed: () => context.go(Routes.catalogue),
                  child: const Text('Choisir ma marque dans le catalogue'),
                ),
              ],
            ),
          )
        else ...[
          if (r.suggestedModel case final m?) ...[
            _Suggested(result: r, model: m, saving: state.saving),
            const SizedBox(height: 12),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 2),
            child: Text(
              r.suggestedModel != null ? 'Ce n\'est pas lui ? Choisissez votre modèle' : 'Choisissez votre modèle',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
            child: Text(
              state.saving
                  ? 'Enregistrement dans votre garage…'
                  : 'Il sera enregistré dans votre garage, avec son VIN.',
              style: TextStyle(color: AppColors.muted),
            ),
          ),
          if (r.models.isEmpty)
            const SoftCard(
              padding: EdgeInsets.all(16),
              child: Text('Aucun modèle de cette marque au catalogue pour le moment.'),
            )
          else
            LayoutBuilder(
              builder: (context, box) => GridView.builder(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: r.models.length,
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 210,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  mainAxisExtent: 112 + MediaQuery.textScalerOf(context).scale(44),
                ),
                itemBuilder: (_, i) => AbsorbPointer(
                  absorbing: state.saving,
                  child: ModelTile(model: r.models[i], onTap: () => cubit.choose(r.models[i])),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

/// Majuscules, lettres et chiffres seulement (les espaces et tirets collés sont retirés).
class _VinFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final clean = cleanVin(newValue.text);
    final text = clean.length > 17 ? clean.substring(0, 17) : clean;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
