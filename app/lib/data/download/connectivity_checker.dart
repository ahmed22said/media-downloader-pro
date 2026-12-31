import 'package:connectivity_plus/connectivity_plus.dart';

enum ConnectivityStatus {
  /// Verified Wi-Fi connection.
  wifi,

  /// Connected, but verified not Wi-Fi (e.g. mobile data / ethernet-less
  /// cellular link).
  other,

  /// No network connection.
  none,

  /// Connected (or possibly connected), but the connection type cannot be
  /// determined with the available APIs.
  unknown,
}

/// Abstraction over "are we on Wi-Fi?" for the Wi-Fi-only setting.
abstract interface class ConnectivityChecker {
  Future<ConnectivityStatus> check();
}

/// Real implementation backed by `connectivity_plus`.
///
/// The previous `dart:io` interface-name heuristic could never verify Wi-Fi
/// on Android, so it reported [ConnectivityStatus.unknown] on any connected
/// device and a Wi-Fi-only download waited forever. `connectivity_plus`
/// answers the actual transport type, so this reports [ConnectivityStatus.wifi]
/// only on a real Wi-Fi/ethernet link, [ConnectivityStatus.other] on mobile
/// data, and [ConnectivityStatus.unknown] only when the platform call itself
/// fails (callers treat that as "do not block", see DownloadEngine).
class PlatformConnectivityChecker implements ConnectivityChecker {
  const PlatformConnectivityChecker();

  @override
  Future<ConnectivityStatus> check() async {
    try {
      final results = await Connectivity().checkConnectivity();
      if (results.isEmpty) return ConnectivityStatus.unknown;
      if (results.contains(ConnectivityResult.wifi) ||
          results.contains(ConnectivityResult.ethernet)) {
        return ConnectivityStatus.wifi;
      }
      if (results.every((r) => r == ConnectivityResult.none)) {
        return ConnectivityStatus.none;
      }
      return ConnectivityStatus.other;
    } catch (_) {
      return ConnectivityStatus.unknown;
    }
  }
}
