import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  static Future<LocationPermission> checkAndRequest() async {
    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.deniedForever) {
      await openAppSettings();
    }

    return permission;
  }

  static Stream<LocationPermission> watchPermissionChanges() async* {
    LocationPermission lastPermission = await Geolocator.checkPermission();

    yield lastPermission;
    while (true) {
      await Future.delayed(const Duration(seconds: 3));
      final current = await Geolocator.checkPermission();
      if (current != lastPermission) {
        yield current;
        lastPermission = current;
      }
    }
  }
}
