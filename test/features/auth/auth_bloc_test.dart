import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/core/error/app_exception.dart';
import 'package:gocab_mobile/core/network/session_events.dart';
import 'package:gocab_mobile/features/auth/domain/entities/app_user.dart';
import 'package:gocab_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:gocab_mobile/features/auth/domain/entities/phone_auth.dart';
import 'package:gocab_mobile/features/auth/presentation/cubit/phone_auth_cubit.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

void main() {
  const user = AppUser(id: 'u1', username: 'client', fullName: 'Client 1', role: 'client');
  late MockAuthRepository repo;
  late SessionEvents session;

  setUpAll(() => registerFallbackValue(CustomerKind.particulier));

  setUp(() {
    repo = MockAuthRepository();
    session = SessionEvents();
  });

  group('AuthBloc', () {
    blocTest<AuthBloc, AuthState>(
      'restores a saved session',
      setUp: () => when(() => repo.restoreSession()).thenAnswer((_) async => user),
      build: () => AuthBloc(repo, sessionEvents: session),
      act: (b) => b.add(const AuthStarted()),
      expect: () => [const AuthState.authenticated(user)],
    );

    blocTest<AuthBloc, AuthState>(
      'is unauthenticated without a session',
      setUp: () => when(() => repo.restoreSession()).thenAnswer((_) async => null),
      build: () => AuthBloc(repo, sessionEvents: session),
      act: (b) => b.add(const AuthStarted()),
      expect: () => [const AuthState.unauthenticated()],
    );

    blocTest<AuthBloc, AuthState>(
      'signs out when the interceptor reports an expired session',
      build: () => AuthBloc(repo, sessionEvents: session),
      seed: () => const AuthState.authenticated(user),
      act: (_) => session.notifyExpired(),
      expect: () => [const AuthState.unauthenticated(message: 'Session expirée. Veuillez vous reconnecter.')],
    );

    blocTest<AuthBloc, AuthState>(
      'logout clears the session',
      setUp: () => when(() => repo.logout()).thenAnswer((_) async {}),
      build: () => AuthBloc(repo, sessionEvents: session),
      seed: () => const AuthState.authenticated(user),
      act: (b) => b.add(const AuthLogoutRequested()),
      expect: () => [const AuthState.unauthenticated()],
      verify: (_) => verify(() => repo.logout()).called(1),
    );
  });

  group('PhoneAuthCubit', () {
    var now = DateTime(2026, 12, 11, 10);
    const challenge = OtpChallenge(
      phone: '+2250758123456',
      displayPhone: '07 58 12 34 56',
      operator: 'Orange',
      channel: OtpChannel.sms,
      expiresIn: Duration(minutes: 5),
      resendIn: Duration(seconds: 45),
    );
    PhoneAuthCubit build() => PhoneAuthCubit(repo, clock: () => now);

    setUp(() => now = DateTime(2026, 12, 11, 10));

    blocTest<PhoneAuthCubit, PhoneAuthState>(
      'rejects a number that is not an Ivorian mobile, without calling the API',
      build: build,
      act: (c) => c.sendCode('02 11 22 33 44'),
      expect: () => [const PhoneAuthState(error: 'Un numéro mobile commence par 07, 05 ou 01.')],
      verify: (_) => verifyNever(
        () => repo.requestOtp(
          phone: any(named: 'phone'),
          channel: OtpChannel.sms,
        ),
      ),
    );

    blocTest<PhoneAuthCubit, PhoneAuthState>(
      'sends the code and moves to the code step',
      setUp: () =>
          when(() => repo.requestOtp(phone: '0758123456', channel: OtpChannel.whatsapp))
              .thenAnswer((_) async => challenge.copyWithChannel(OtpChannel.whatsapp)),
      build: build,
      act: (c) {
        c.setChannel(OtpChannel.whatsapp);
        return c.sendCode('+225 07 58 12 34 56');
      },
      skip: 2,
      expect: () => [
        PhoneAuthState(
          step: PhoneAuthStep.code,
          channel: OtpChannel.whatsapp,
          challenge: challenge.copyWithChannel(OtpChannel.whatsapp),
          resendAt: DateTime(2026, 12, 11, 10, 0, 45),
        ),
      ],
    );

    blocTest<PhoneAuthCubit, PhoneAuthState>(
      'known number: the session opens',
      setUp: () =>
          when(() => repo.verifyOtp(phone: '+2250758123456', code: '123456'))
              .thenAnswer((_) async => const OtpSignedIn(user)),
      build: build,
      seed: () => const PhoneAuthState(step: PhoneAuthStep.code, challenge: challenge),
      act: (c) => c.verify('123456'),
      expect: () => [
        const PhoneAuthState(step: PhoneAuthStep.code, challenge: challenge, busy: true),
        const PhoneAuthState(step: PhoneAuthStep.code, challenge: challenge, user: user),
      ],
    );

    blocTest<PhoneAuthCubit, PhoneAuthState>(
      'new number: asks for the profile, then creates the account',
      setUp: () {
        when(() => repo.verifyOtp(phone: '+2250758123456', code: '123456'))
            .thenAnswer((_) async => const OtpProfileRequired('signup'));
        when(() => repo.completeSignup(signupToken: 'signup', name: 'Kouassi Yao', kind: CustomerKind.mecanicien))
            .thenAnswer((_) async => user);
      },
      build: build,
      seed: () => const PhoneAuthState(step: PhoneAuthStep.code, challenge: challenge),
      act: (c) async {
        await c.verify('123456');
        await c.completeProfile(name: '  Kouassi   Yao ', kind: null);
        await c.completeProfile(name: 'Kouassi   Yao', kind: CustomerKind.mecanicien);
      },
      skip: 1,
      expect: () => [
        const PhoneAuthState(step: PhoneAuthStep.profile, challenge: challenge, signupToken: 'signup'),
        const PhoneAuthState(
          step: PhoneAuthStep.profile,
          challenge: challenge,
          signupToken: 'signup',
          error: 'Choisissez votre profil.',
        ),
        const PhoneAuthState(step: PhoneAuthStep.profile, challenge: challenge, signupToken: 'signup', busy: true),
        const PhoneAuthState(step: PhoneAuthStep.profile, challenge: challenge, signupToken: 'signup', user: user),
      ],
    );

    blocTest<PhoneAuthCubit, PhoneAuthState>(
      'wrong code: message from the API and the boxes are flagged',
      setUp: () => when(
        () => repo.verifyOtp(
          phone: any(named: 'phone'),
          code: any(named: 'code'),
        ),
      ).thenThrow(const AppException('Code incorrect. Il vous reste 4 essais.', statusCode: 422)),
      build: build,
      seed: () => const PhoneAuthState(step: PhoneAuthStep.code, challenge: challenge),
      act: (c) => c.verify('000000'),
      skip: 1,
      expect: () => [
        const PhoneAuthState(
          step: PhoneAuthStep.code,
          challenge: challenge,
          error: 'Code incorrect. Il vous reste 4 essais.',
          codeRejected: true,
        ),
      ],
    );

    blocTest<PhoneAuthCubit, PhoneAuthState>(
      'resend waits for the countdown',
      setUp: () =>
          when(() => repo.requestOtp(phone: '+2250758123456', channel: OtpChannel.whatsapp))
              .thenAnswer((_) async => challenge.copyWithChannel(OtpChannel.whatsapp)),
      build: build,
      seed: () =>
          PhoneAuthState(step: PhoneAuthStep.code, challenge: challenge, resendAt: DateTime(2026, 12, 11, 10, 0, 45)),
      act: (c) async {
        await c.resend(channel: OtpChannel.whatsapp); // trop tôt : ignoré
        now = DateTime(2026, 12, 11, 10, 1);
        await c.resend(channel: OtpChannel.whatsapp);
      },
      verify: (_) => verify(() => repo.requestOtp(phone: '+2250758123456', channel: OtpChannel.whatsapp)).called(1),
    );

    blocTest<PhoneAuthCubit, PhoneAuthState>(
      'expired sign-up: back to the number with a clear message',
      setUp: () => when(
        () => repo.completeSignup(
          signupToken: any(named: 'signupToken'),
          name: any(named: 'name'),
          kind: any(named: 'kind'),
        ),
      ).thenThrow(const AppException('Vérification expirée.', statusCode: 403)),
      build: build,
      seed: () => const PhoneAuthState(step: PhoneAuthStep.profile, challenge: challenge, signupToken: 'old'),
      act: (c) => c.completeProfile(name: 'Kouassi', kind: CustomerKind.particulier),
      skip: 1,
      expect: () => [
        const PhoneAuthState(
          step: PhoneAuthStep.phone,
          challenge: challenge,
          signupToken: 'old',
          error: 'Vérification expirée. Recevez un nouveau code pour continuer.',
        ),
      ],
    );
  });
}

extension on OtpChallenge {
  OtpChallenge copyWithChannel(OtpChannel c) => OtpChallenge(
    phone: phone,
    displayPhone: displayPhone,
    operator: operator,
    channel: c,
    expiresIn: expiresIn,
    resendIn: resendIn,
  );
}
