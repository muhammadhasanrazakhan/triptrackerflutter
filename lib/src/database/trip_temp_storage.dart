import 'dart:convert';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';

class TripPoint {
  final double lat;
  final double lng;
  final DateTime timestamp;
  final double? accuracy;
  final double? speed;

  TripPoint({
    required this.lat,
    required this.lng,
    required this.timestamp,
    this.accuracy,
    this.speed,
  });

  Map<String, dynamic> toJson() => {
        'lat': lat,
        'lng': lng,
        'timestamp': timestamp.toIso8601String(),
        'accuracy': accuracy,
        'speed': speed,
      };

  static TripPoint fromJson(Map<String, dynamic> json) => TripPoint(
        lat: json['lat'],
        lng: json['lng'],
        timestamp: DateTime.parse(json['timestamp']),
        accuracy: (json['accuracy'] as num?)?.toDouble(),
        speed: (json['speed'] as num?)?.toDouble(),
      );

  LatLng get latLng => LatLng(lat, lng);
}

class TripTempStorage {
  static const _key = 'current_trip_points';
  static const _fileName = 'current_trip_points.json';

  static bool _isTripActive = true;

  static void setTripActive(bool active) {
    _isTripActive = active;
  }

  /// ✅ Detect if app has background (ALWAYS) location permission
  static Future<bool> get _isBackgroundMode async {
    try {
      final permission = await Geolocator.checkPermission();
      return permission == LocationPermission.always;
    } catch (e) {
      // print('⚠️ Error checking permission: $e');
      return false;
    }
  }

  /// ✅ Add a new point safely (works in both foreground + background)
  static Future<void> addPoint(TripPoint point) async {
    if (!_isTripActive) {
      // print('⚠️ Trip stopped — ignoring new background points');
      return;
    }

    final data = point.toJson();
    final isBg = await _isBackgroundMode;

    if (isBg) {
      // 🛰 Background (permission: ALWAYS) → file-based write
      try {
        final file = await _getFile();
        List points = [];

        if (await file.exists()) {
          final content = await file.readAsString();
          if (content.isNotEmpty) points = jsonDecode(content);
        }

        points.add(data);
        await file.writeAsString(jsonEncode(points));
        // print('💾 [BG] Point saved to file: $data');
      } catch (e) {
        // print('❌ [BG] Error writing to file: $e');
      }
    } else {
      // 📱 Foreground (permission: WHILE_IN_USE) → SharedPreferences
      try {
        final prefs = await SharedPreferences.getInstance();
        final list = prefs.getStringList(_key) ?? [];
        list.add(jsonEncode(data));
        await prefs.setStringList(_key, list);
        // print('💾 [FG] Point saved to SharedPreferences: $data');
      } catch (e) {
        // print('❌ [FG] Error writing to SharedPreferences: $e');
      }
    }
  }

  /// ✅ Get saved points (works in both cases)
  static Future<List<TripPoint>> getPoints() async {
    try {
      final isBg = await _isBackgroundMode;

      if (isBg) {
        // 📂 Read from file
        final file = await _getFile();
        if (!await file.exists()) return [];
        final content = await file.readAsString();
        if (content.isEmpty) return [];
        final data = jsonDecode(content) as List;
        return data
            .map((e) => TripPoint.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } else {
        // 🧠 Read from SharedPreferences
        final prefs = await SharedPreferences.getInstance();
        final data = prefs.getStringList(_key) ?? [];
        return data.map((e) {
          final p = jsonDecode(e);
          return TripPoint.fromJson(Map<String, dynamic>.from(p));
        }).toList();
      }
    } catch (e) {
      // print('❌ Error reading stored points: $e');
      return [];
    }
  }

  /// ✅ Clear storage (both background file + prefs)
  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);

      final file = await _getFile();
      if (await file.exists()) await file.delete();

      // print('🧹 Cleared all stored points.');
    } catch (e) {
      // print('❌ Error clearing storage: $e');
    }
  }

  /// ✅ Check if any points exist
  static Future<bool> hasData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(_key)) return true;

      final file = await _getFile();
      return await file.exists();
    } catch (e) {
      // print('❌ Error checking data existence: $e');
      return false;
    }
  }

  /// ✅ Helper — get file path for background write
  static Future<File> _getFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  // 🧭 Track if background tracking was running before app kill
  static const _bgTrackingKey = 'bg_tracking_active';

  static Future<void> saveBackgroundTrackingState(bool isActive) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_bgTrackingKey, isActive);
  }

  static Future<bool> wasBackgroundTrackingActive() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_bgTrackingKey) ?? false;
  }

  static Future<void> clearBackgroundTrackingState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_bgTrackingKey);
  }
}

