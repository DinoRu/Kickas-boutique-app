import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/network/session_events.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';

part 'auth_event.dart';
part 'auth_state.dart';

/// Session globale : seule source de vérité « connecté / pas connecté ».
/// Le routeur s'y abonne pour ses redirections.
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc(this._repository, {required SessionEvents sessionEvents}) : super(const AuthState.unknown()) {
    on<AuthStarted>(_onStarted);
    on<AuthLoggedIn>((e, emit) => emit(AuthState.authenticated(e.user)));
    on<AuthLogoutRequested>(_onLogout);
    on<AuthSessionExpired>(_onExpired);
    _expiredSub = sessionEvents.expired.listen((_) => add(const AuthSessionExpired()));
  }

  final AuthRepository _repository;
  late final StreamSubscription<void> _expiredSub;

  Future<void> _onStarted(AuthStarted event, Emitter<AuthState> emit) async {
    try {
      final user = await _repository.restoreSession();
      emit(user == null ? const AuthState.unauthenticated() : AuthState.authenticated(user));
    } on AppException catch (e) {
      emit(AuthState.unauthenticated(message: e.message));
    }
  }

  Future<void> _onLogout(AuthLogoutRequested event, Emitter<AuthState> emit) async {
    await _repository.logout();
    emit(AuthState.unauthenticated(message: event.message));
  }

  void _onExpired(AuthSessionExpired event, Emitter<AuthState> emit) {
    if (state.status != AuthStatus.authenticated) return;
    emit(const AuthState.unauthenticated(message: 'Session expirée. Veuillez vous reconnecter.'));
  }

  @override
  Future<void> close() {
    _expiredSub.cancel();
    return super.close();
  }
}
