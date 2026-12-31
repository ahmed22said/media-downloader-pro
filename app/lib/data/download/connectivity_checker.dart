import 'dart:io';

enum ConnectivityStatus {
  /// Verified Wi-Fi connection.
  wifi,

  /// Connected, but verified not Wi-Fi (e.g. mobile data / ethernet).
  other,

  /// No network connection.
  none,

  /// Connected (or possibly connected), but the connection type cannot be
  /// determined with the available APIs.
  unknown,
}

/// Abstraction over "are we on Wi-Fi?" for the Wi-Fi-only setting.
///
/// LIMITATION / TODO: the approved dependency list does not include
/// `connectivity_plus`, and `dart:io`'s [NetworkInterface] cannot reliably
/// distinguish Wi-Fi from mobile data on Android (interface names like
/// `wlan0`/`rmnet0` are device-dependent heuristics, not a contract).
/// [InterfaceConnectivityChecker] therefore reports
/// [ConnectivityStatus.unknown] when interfaces exist, and the engine —
/// honestly, rather than pretending — will not start a Wi-Fi-only download
/// until Wi-Fi is *verified*. To make Wi-Fi-only fully functional, add
/// `connectivity_plus` to pubspec and implement this interface with it
/// (one small class; the engine needs no changes).
abstract interface class ConnectivityChecker {
  Future<ConnectivityStatus> check();
}

class InterfaceConnectivityChecker implements ConnectivityChecker {
  const InterfaceConnectivityChecker();

  @override
  Future<ConnectivityStatus> check() async {
    try {
      final interfaces = await NetworkInterface.list(
        includeLoopback: false,
        type: InternetAddressType.any,
      );
      final hasAddress = interfaces.any((i) => i.addresses.isNotEmpty);
      return hasAddress ? ConnectivityStatus.unknown : ConnectivityStatus.none;
    } catch (_) {
      return ConnectivityStatus.unknown;
    }
  }
}
