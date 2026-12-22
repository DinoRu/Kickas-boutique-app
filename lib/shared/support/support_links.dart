import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/env.dart';
import '../widgets/state_views.dart';

/// Conversation WhatsApp avec le service client, message déjà rédigé.
Uri supportWhatsApp([String? message]) => Uri.https(
  'wa.me',
  Env.supportPhone.replaceAll(RegExp(r'[^0-9]'), ''),
  message == null || message.isEmpty ? null : {'text': message},
);

/// Message prêt à envoyer pour une pièce introuvable.
String partRequestMessage({String? part, String? vehicle}) {
  final what = [if (part?.trim().isNotEmpty == true) part!.trim(), if (vehicle != null) 'pour $vehicle'].join(' ');
  return what.isEmpty
      ? 'Bonjour Kickas, je cherche une pièce. Je vous envoie une photo.'
      : 'Bonjour Kickas, je cherche : $what. Je vous envoie une photo de la pièce ou de la carte grise.';
}

Future<void> openExternal(BuildContext context, Uri uri) async {
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!ok && context.mounted) showSnack(context, "Impossible d'ouvrir ce lien sur ce téléphone.", error: true);
}
