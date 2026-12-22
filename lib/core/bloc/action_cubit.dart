import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../error/app_exception.dart';

enum ActionStatus { idle, running, done, failed }

class ActionState<T> extends Equatable {
  const ActionState({this.status = ActionStatus.idle, this.result, this.error});

  final ActionStatus status;
  final T? result;
  final String? error;

  bool get isRunning => status == ActionStatus.running;

  @override
  List<Object?> get props => [status, result, error];
}

/// Une action envoyée au serveur (enregistrer un formulaire, supprimer…) : en cours, terminée ou en erreur.
/// Un seul envoi à la fois : un double appui ne part pas deux fois.
class ActionCubit<T> extends Cubit<ActionState<T>> {
  ActionCubit() : super(ActionState<T>());

  Future<bool> run(Future<T> Function() action) async {
    if (state.isRunning) return false;
    emit(ActionState<T>(status: ActionStatus.running, result: state.result));
    try {
      final result = await action();
      if (!isClosed) emit(ActionState<T>(status: ActionStatus.done, result: result));
      return true;
    } on AppException catch (e) {
      if (!isClosed) emit(ActionState<T>(status: ActionStatus.failed, result: state.result, error: e.message));
      return false;
    }
  }
}
