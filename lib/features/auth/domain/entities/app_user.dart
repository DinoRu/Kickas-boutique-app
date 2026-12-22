import 'package:equatable/equatable.dart';

class AppUser extends Equatable {
  const AppUser({
    required this.id,
    required this.username,
    required this.fullName,
    required this.role,
    this.avatarUrl,
    this.phone,
  });

  final String id;
  final String username;
  final String fullName;
  final String role;
  final String? avatarUrl;

  /// Numéro vérifié (`+2250758123456`), pour les comptes connectés par téléphone.
  final String? phone;

  bool get isAdmin => role == 'admin';

  @override
  List<Object?> get props => [id, username, fullName, role, avatarUrl, phone];
}
