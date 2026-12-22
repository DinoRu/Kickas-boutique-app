import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/ci_phone.dart';
import '../../domain/entities/phone_auth.dart';
import '../../domain/repositories/auth_repository.dart';

enum PhoneAuthStep { phone, code, profile }

class PhoneAuthState extends Equatable {
  const PhoneAuthState({
    this.step = PhoneAuthStep.phone,
    this.channel = OtpChannel.sms,
    this.challenge,
    this.signupToken,
    this.busy = false,
    this.error,
    this.codeRejected = false,
    this.resendAt,
    this.user,
  });

  final PhoneAuthStep step;
  final OtpChannel channel;
  final OtpChallenge? challenge;
  final String? signupToken;

  /// Envoi, vérification ou création en cours.
  final bool busy;
  final String? error;

  /// Le dernier code saisi a été refusé (cases en rouge, saisie effacée).
  final bool codeRejected;

  /// Instant à partir duquel un nouveau code peut être demandé.
  final DateTime? resendAt;

  /// Renseigné quand la session est ouverte.
  final AppUser? user;

  PhoneAuthState copyWith({
    PhoneAuthStep? step,
    OtpChannel? channel,
    OtpChallenge? challenge,
    String? signupToken,
    bool? busy,
    String? Function()? error,
    bool? codeRejected,
    DateTime? resendAt,
    AppUser? user,
  }) => PhoneAuthState(
    step: step ?? this.step,
    channel: channel ?? this.channel,
    challenge: challenge ?? this.challenge,
    signupToken: signupToken ?? this.signupToken,
    busy: busy ?? this.busy,
    error: error == null ? this.error : error(),
    codeRejected: codeRejected ?? this.codeRejected,
    resendAt: resendAt ?? this.resendAt,
    user: user ?? this.user,
  );

  @override
  List<Object?> get props => [step, channel, challenge, signupToken, busy, error, codeRejected, resendAt, user];
}

/// Parcours unique de connexion / inscription : numéro → code → (nouveau numéro) profil.
class PhoneAuthCubit extends Cubit<PhoneAuthState> {
  PhoneAuthCubit(this._repository, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now,
      super(const PhoneAuthState());

  final AuthRepository _repository;
  final DateTime Function() _now;

  void setChannel(OtpChannel channel) => emit(state.copyWith(channel: channel, error: () => null));

  /// Étape 1 : envoie le code au numéro saisi (10 chiffres).
  Future<void> sendCode(String rawPhone) async {
    if (state.busy) return;
    final digits = CiPhone.digits(rawPhone);
    final invalid = CiPhone.validate(digits);
    if (invalid != null) {
      emit(state.copyWith(error: () => invalid));
      return;
    }
    // Même numéro, code encore valable et renvoi pas encore permis : on reprend simplement l'écran du code.
    final c = state.challenge;
    if (c != null && c.phone.endsWith(digits) && c.channel == state.channel && !canResend) {
      emit(state.copyWith(step: PhoneAuthStep.code, error: () => null, codeRejected: false));
      return;
    }
    await _send(digits, state.channel, nextStep: PhoneAuthStep.code);
  }

  /// Étape 2 : nouveau code, éventuellement par l'autre canal.
  Future<void> resend({OtpChannel? channel}) async {
    final c = state.challenge;
    if (c == null || state.busy || !canResend) return;
    await _send(c.phone, channel ?? state.channel, nextStep: PhoneAuthStep.code);
  }

  bool get canResend => state.resendAt == null || !_now().isBefore(state.resendAt!);

  Future<void> _send(String phone, OtpChannel channel, {required PhoneAuthStep nextStep}) async {
    emit(state.copyWith(busy: true, channel: channel, error: () => null, codeRejected: false));
    try {
      final challenge = await _repository.requestOtp(phone: phone, channel: channel);
      emit(
        state.copyWith(
          step: nextStep,
          busy: false,
          challenge: challenge,
          channel: challenge.channel,
          resendAt: _now().add(challenge.resendIn),
        ),
      );
    } on AppException catch (e) {
      emit(state.copyWith(busy: false, error: () => e.message));
    }
  }

  /// Étape 2 : vérifie les 6 chiffres.
  Future<void> verify(String code) async {
    final c = state.challenge;
    if (c == null || state.busy || code.length != 6) return;
    emit(state.copyWith(busy: true, error: () => null, codeRejected: false));
    try {
      switch (await _repository.verifyOtp(phone: c.phone, code: code)) {
        case OtpSignedIn(:final user):
          emit(state.copyWith(busy: false, user: user));
        case OtpProfileRequired(:final signupToken):
          emit(state.copyWith(busy: false, step: PhoneAuthStep.profile, signupToken: signupToken));
      }
    } on AppException catch (e) {
      emit(state.copyWith(busy: false, error: () => e.message, codeRejected: e.kind != AppErrorKind.network));
    }
  }

  /// Retour à la saisie du numéro (« Modifier »).
  void editNumber() => emit(state.copyWith(step: PhoneAuthStep.phone, error: () => null, codeRejected: false));

  /// Étape 3 : nom et profil d'un nouveau numéro.
  Future<void> completeProfile({required String name, required CustomerKind? kind}) async {
    final token = state.signupToken;
    if (token == null || state.busy) return;
    final n = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (n.length < 2) {
      emit(state.copyWith(error: () => 'Indiquez votre nom (2 caractères au moins).'));
      return;
    }
    if (kind == null) {
      emit(state.copyWith(error: () => 'Choisissez votre profil.'));
      return;
    }
    emit(state.copyWith(busy: true, error: () => null));
    try {
      final user = await _repository.completeSignup(signupToken: token, name: n, kind: kind);
      emit(state.copyWith(busy: false, user: user));
    } on AppException catch (e) {
      // Jeton d'inscription expiré : on repart du numéro.
      final expired = e.statusCode == 403 || e.statusCode == 401;
      emit(
        state.copyWith(
          busy: false,
          step: expired ? PhoneAuthStep.phone : null,
          error: () => expired ? 'Vérification expirée. Recevez un nouveau code pour continuer.' : e.message,
        ),
      );
    }
  }
}
