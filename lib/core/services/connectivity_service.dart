import 'package:connectivity_plus/connectivity_plus.dart';

abstract class ConnectivityService {
  Future<bool> isOnline();
}

class DeviceConnectivityService implements ConnectivityService {
  final _c = Connectivity();
  @override
  Future<bool> isOnline() async {
    final r = await _c.checkConnectivity();
    return r.any((e) => e != ConnectivityResult.none);
  }
}

class FixedConnectivityService implements ConnectivityService {
  final bool online;
  FixedConnectivityService(this.online);
  @override
  Future<bool> isOnline() async => online;
}
