import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';

/// Attend [duration] de calme avant de traiter l'événement, puis annule le
/// traitement en cours si un nouvel événement arrive (recherche au fil de la frappe).
EventTransformer<E> debounceRestartable<E>(Duration duration) {
  return (events, mapper) => restartable<E>()(_debounce(events, duration), mapper);
}

Stream<E> _debounce<E>(Stream<E> source, Duration duration) {
  late StreamController<E> controller;
  Timer? timer;
  StreamSubscription<E>? sub;
  controller = StreamController<E>(
    sync: true,
    onListen: () {
      sub = source.listen(
        (event) {
          timer?.cancel();
          timer = Timer(duration, () => controller.add(event));
        },
        onError: controller.addError,
        onDone: () {
          timer?.cancel();
          controller.close();
        },
      );
    },
    onCancel: () {
      timer?.cancel();
      return sub?.cancel();
    },
  );
  return controller.stream;
}
