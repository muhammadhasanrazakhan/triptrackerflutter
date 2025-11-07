import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'dart:convert';
import 'dart:math';

class TripDatabase {
  static Database? _db;

  static Future<Database> _database() async {
    if (_db != null) return _db!;
    final path = join(await getDatabasesPath(), 'trips.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) {
        db.execute('''
          CREATE TABLE trips(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            date TEXT,
            points TEXT,
            duration INTEGER,
            distance REAL
          )
        ''');
      },
    );
    return _db!;
  }

  static Future<void> insertTrip(List<LatLng> points) async {
    final db = await _database();
    final pointsJson = jsonEncode(points
        .map((p) => {'lat': p.latitude, 'lng': p.longitude})
        .toList());
    await db.insert('trips', {
      'date': DateTime.now().toIso8601String(),
      'points': pointsJson,
    });
  }

  static Future<void> insertTripPoints(List<dynamic> points) async {
    final db = await _database();
    final pointsJson = jsonEncode(points.map((p) => p.toJson()).toList());
    await db.insert('trips', {
      'date': DateTime.now().toIso8601String(),
      'points': pointsJson,
    });
  }

  static Future<void> insertTripPointsWithMeta(List<dynamic> points) async {
    if (points.isEmpty) return;
    final db = await _database();
    final pointsJson = jsonEncode(points.map((p) => p.toJson()).toList());
    final start = points.first.timestamp;
    final end = points.last.timestamp;
    final duration = end.difference(start).inSeconds;
    double totalDistance = 0;
    for (int i = 1; i < points.length; i++) {
      final p1 = points[i - 1];
      final p2 = points[i];
      totalDistance += _haversine(
        p1.lat,
        p1.lng,
        p2.lat,
        p2.lng,
      );
    }
    await db.insert('trips', {
      'date': start.toIso8601String(),
      'points': pointsJson,
      'duration': duration,
      'distance': totalDistance,
    });
  }

  static double _haversine(double lat1, double lon1, double lat2, double lon2) {
    const R = 6371000.0; // meters
    final dLat = (lat2 - lat1) * pi / 180.0;
    final dLon = (lon2 - lon1) * pi / 180.0;
    final a =
        (sin(dLat / 2) * sin(dLat / 2)) +
        cos(lat1 * pi / 180.0) *
            cos(lat2 * pi / 180.0) *
            (sin(dLon / 2) * sin(dLon / 2));
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return R * c;
  }

  static Future<List<Map<String, dynamic>>> getTrips() async {
    final db = await _database();
    return db.query('trips', orderBy: 'id DESC');
  }

  static Future<void> clearTrips() async {
    final db = await _database();
    await db.delete('trips');
  }

  /// 🗑 Delete specific trip by ID
  static Future<void> deleteTrip(int id) async {
    final db = await _database();
    await db.delete(
      'trips',
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
