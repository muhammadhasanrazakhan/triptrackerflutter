// lib/services/location_service.dart
import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../database/trip_temp_storage.dart';

class LocationService {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();

  StreamSubscription<Position>? _positionStream;
  final Set<void Function(LatLng)> _listeners = {}; // Use Set for uniqueness
  LatLng? _lastPoint;
  LatLng? get lastPoint => _lastPoint;

  bool get isTracking => _positionStream != null;

  Future<void> startTracking() async {
    if (_positionStream != null) return; // already running

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      // print('❌ Location service disabled');
      return;
    }

    final permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      // print('❌ Location permission denied');
      return;
    }

    final stream = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      ),
    );

    _positionStream = stream.listen(
      (pos) async {
        final newPoint = TripPoint(
          lat: pos.latitude,
          lng: pos.longitude,
          timestamp: pos.timestamp,
          accuracy: pos.accuracy,
          speed: pos.speed,
        );

        // 🧠 Avoid duplicates (same as last recorded)
        if (_lastPoint != null &&
            _lastPoint!.latitude == newPoint.lat &&
            _lastPoint!.longitude == newPoint.lng) {
          return;
        }

        _lastPoint = LatLng(newPoint.lat, newPoint.lng);
        await TripTempStorage.addPoint(newPoint);

        for (final listener in List.of(_listeners)) {
          listener(LatLng(newPoint.lat, newPoint.lng));
        }
      },
      onError: (e) => print('⚠️ Geolocator error: $e'),
      cancelOnError: false,
    );

    // print('✅ Foreground tracking started');
  }

  void addListener(void Function(LatLng) listener) {
    _listeners.add(listener);
  }

  void removeListener(void Function(LatLng) listener) {
    _listeners.remove(listener);
  }

  Future<void> stopTracking() async {
    await _positionStream?.cancel();
    _positionStream = null;
    // print('⏹️ Foreground tracking stopped');
  }
}
