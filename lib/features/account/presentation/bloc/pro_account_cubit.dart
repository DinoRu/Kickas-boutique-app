import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/bloc/load_status.dart';
import '../../../../core/error/app_exception.dart';
import '../../domain/entities/pro_account.dart';
import '../../domain/repositories/account_repository.dart';

class ProAccountState extends Equatable {
  const ProAccountState({this.status = LoadStatus.initial, this.pro, this.error});

  final LoadStatus status;
  final ProAccount? pro;
  final String? error;

  @override
  List<Object?> get props => [status, pro, error];
}

class ProAccountCubit extends Cubit<ProAccountState> {
  ProAccountCubit(this._repository) : super(const ProAccountState());

  final AccountRepository _repository;

  Future<void> load() async {
    emit(const ProAccountState(status: LoadStatus.loading));
    try {
      emit(ProAccountState(status: LoadStatus.success, pro: await _repository.proAccount()));
    } on AppException catch (e) {
      emit(ProAccountState(status: LoadStatus.failure, error: e.message));
    }
  }
}
