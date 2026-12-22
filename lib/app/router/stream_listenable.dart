import 'dart:async';

import 'package:flutter/foundation.dart';

/// Rejoue les redirections de go_router à chaque changement d'un flux (état d'auth).
class StreamListenable extends ChangeNotifier {
  StreamListenable(Stream<dynamic> stream) {
    _sub = stream.asBroadcastStream().listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
