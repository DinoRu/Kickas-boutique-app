import 'package:flutter/services.dart';
import 'package:flutter_native_contact_picker/flutter_native_contact_picker.dart';

import '../../features/auth/domain/entities/ci_phone.dart';

/// Contact choisi dans le répertoire du téléphone.
class PickedContact {
  const PickedContact({required this.name, required this.phone});

  final String name;

  /// Numéro tel quel ; un numéro ivoirien est ramené à ses 10 chiffres (« 07 58 12 34 56 »).
  final String phone;
}

/// Choix d'un contact dans le répertoire.
abstract interface class ContactPicker {
  /// `null` si la personne annule.
  Future<PickedContact?> pick();
}

/// Sélecteur natif du téléphone (iOS et Android) : la personne choisit un contact et un numéro.
/// L'application ne lit que ce contact-là : aucune autorisation d'accès au répertoire n'est demandée.
class NativeContactPicker implements ContactPicker {
  const NativeContactPicker();

  @override
  Future<PickedContact?> pick() async {
    try {
      final c = await FlutterNativeContactPicker().selectPhoneNumber();
      if (c == null) return null;
      final raw = c.selectedPhoneNumber ?? c.phoneNumbers?.firstOrNull ?? '';
      return PickedContact(name: (c.fullName ?? '').trim(), phone: normalizePhone(raw));
    } on PlatformException {
      return null;
    }
  }
}

/// Numéro ivoirien → « 07 58 12 34 56 » ; autre numéro → gardé tel quel (espaces réduits).
String normalizePhone(String raw) {
  final d = CiPhone.digits(raw);
  if (d.length == CiPhone.length) return CiPhone.format(d);
  return raw.trim().replaceAll(RegExp(r'\s+'), ' ');
}
