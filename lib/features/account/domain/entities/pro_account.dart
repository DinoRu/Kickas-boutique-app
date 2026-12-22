import 'package:equatable/equatable.dart';

import 'profile.dart';

/// Pièces du dossier de vérification d'un compte pro.
class ProVerification extends Equatable {
  const ProVerification({this.idCards = 0, this.premisesPhotos = 0, this.location = false, this.complete = false});

  final int idCards;
  final int premisesPhotos;
  final bool location;
  final bool complete;

  @override
  List<Object?> get props => [idCards, premisesPhotos, location, complete];
}

class ProAccount extends Equatable {
  const ProAccount({
    this.status = ProStatus.none,
    this.type,
    this.typeLabel,
    this.company,
    this.address,
    this.adminNote,
    this.requestedAt,
    this.verification = const ProVerification(),
  });

  final ProStatus status;
  final String? type;
  final String? typeLabel;
  final String? company;
  final String? address;

  /// Motif de refus (renseigné seulement si refusée).
  final String? adminNote;
  final DateTime? requestedAt;
  final ProVerification verification;

  @override
  List<Object?> get props => [status, type, company, address, adminNote, verification];
}
