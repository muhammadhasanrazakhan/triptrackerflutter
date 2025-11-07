import 'dart:async';
import 'dart:ui';
import 'dart:isolate';
import 'package:flutter/foundation.dart';
import 'package:background_locator_2/background_locator.dart';
import 'package:background_locator_2/location_dto.dart';
import 'package:background_locator_2/settings/android_settings.dart';
import 'package:background_locator_2/settings/ios_settings.dart';
import 'package:background_locator_2/settings/locator_settings.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../database/trip_temp_storage.dart';

class BackgroundLocationRepository {
  static const _portName = 'background_location_port';
  static final BackgroundLocationRepository _instance = BackgroundLocationRepository._internal();
  factory BackgroundLocationRepository() => _instance;
  BackgroundLocationRepository._internal();

  final Set<void Function(LatLng)> _listeners = {}; // Use Set for uniqueness
  ReceivePort? _port;

  bool _isRunning = false;
  bool get isRunning => _isRunning;

  // ✅ Add listener (for TrackingScreen UI)
  void addListener(void Function(LatLng) listener) {
    _listeners.add(listener);
  }

  void removeListener(void Function(LatLng) listener) {
    _listeners.remove(listener);
  }

  Future<void> start() async {

    TripTempStorage.setTripActive(true);
    if (_isRunning) return;

    await BackgroundLocator.initialize();
    IsolateNameServer.removePortNameMapping(_portName);

    _port = ReceivePort();
    IsolateNameServer.registerPortWithName(_port!.sendPort, _portName);

    // 🔁 Listen to data from background isolate
    _port!.listen((data) async {
      if (data is Map) {
        final lat = data['lat'] as double;
        final lng = data['lng'] as double;
        // Optionally parse timestamp, accuracy, speed
        // final timestamp = data['timestamp'] != null ? DateTime.parse(data['timestamp']) : DateTime.now();
        // final accuracy = (data['accuracy'] as num?)?.toDouble();
        // final speed = (data['speed'] as num?)?.toDouble();
        final point = LatLng(lat, lng);
        // 🔔 Notify all listeners (like UI)
        for (var listener in _listeners) {
          listener(point);
        }
        // debugPrint('✅ BG point received & stored: $lat, $lng');
      }
    });

    await BackgroundLocator.registerLocationUpdate(
      backgroundCallback,
      initCallback: backgroundInitCallback,
      disposeCallback: backgroundDisposeCallback,
      autoStop: false,
      androidSettings: AndroidSettings(
        accuracy: LocationAccuracy.NAVIGATION,
        interval: 5,
        distanceFilter: 0,
        androidNotificationSettings: AndroidNotificationSettings(
          notificationChannelName: 'Tracking Channel',
          notificationTitle: 'Tracking Active',
          notificationMsg: 'Background location tracking running',
          notificationBigMsg:
              'Tracking your trip even when the app is minimized.',
        ),
      ),
      iosSettings: IOSSettings(
        accuracy: LocationAccuracy.NAVIGATION,
        distanceFilter: 0,
      ),
    );

    _isRunning = true;
    debugPrint("🚀 Background tracking started");
  }

  Future<void> stop() async {
    if (!_isRunning) return;
    
    TripTempStorage.setTripActive(false); // 🛑 Stop further writes

    await BackgroundLocator.unRegisterLocationUpdate();
    IsolateNameServer.removePortNameMapping(_portName);
    _port?.close();
    _listeners.clear();
    _isRunning = false;

    debugPrint("🛑 Background tracking stopped & file writes disabled");
  }
}

@pragma('vm:entry-point')
void backgroundCallback(LocationDto locationDto) async {
  final sendPort =
      IsolateNameServer.lookupPortByName(BackgroundLocationRepository._portName);
  sendPort?.send({
    'lat': locationDto.latitude,
    'lng': locationDto.longitude,
    'timestamp': DateTime.now().toIso8601String(),
    'accuracy': locationDto.accuracy,
    'speed': locationDto.speed,
  });
  final point = TripPoint(
    lat: locationDto.latitude,
    lng: locationDto.longitude,
    timestamp: DateTime.now(),
    accuracy: locationDto.accuracy,
    speed: locationDto.speed,
  );
  await TripTempStorage.addPoint(point);
  debugPrint("Background point: ${locationDto.latitude}, ${locationDto.longitude}, accuracy: ${locationDto.accuracy}, speed: ${locationDto.speed}");
}

@pragma('vm:entry-point')
void backgroundInitCallback(Map<dynamic, dynamic> params) {
  debugPrint('📡 Background locator initialized');
}

@pragma('vm:entry-point')
void backgroundDisposeCallback() {
  debugPrint('🧹 Background locator disposed');
}
