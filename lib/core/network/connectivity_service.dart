import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:get/get.dart';

class ConnectivityService extends GetxService {
  final Connectivity _connectivity;
  final RxBool isOnline = true.obs;

  StreamSubscription<List<ConnectivityResult>>? _subscription;
  final _reconnectController = StreamController<void>.broadcast();

  Stream<void> get onReconnected => _reconnectController.stream;

  ConnectivityService({Connectivity? connectivity})
    : _connectivity = connectivity ?? Connectivity();

  Future<ConnectivityService> init() async {
    final initial = await _connectivity.checkConnectivity();
    isOnline.value = _hasConnection(initial);

    _subscription = _connectivity.onConnectivityChanged.listen((results) {
      final wasOffline = !isOnline.value;
      final nowOnline = _hasConnection(results);
      isOnline.value = nowOnline;

      if (wasOffline && nowOnline) {
        _reconnectController.add(null);
      }
    });
    return this;
  }

  bool _hasConnection(List<ConnectivityResult> results) {
    return results.any((r) => r != ConnectivityResult.none);
  }

  @override
  void onClose() {
    _subscription?.cancel();
    _reconnectController.close();
    super.onClose();
  }
}
