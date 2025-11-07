import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../components/map_preview.dart';
import '../services/location_service.dart';
import '../services/background_location_repository.dart';
import '../services/permission_service.dart';
import 'package:geolocator/geolocator.dart';
import '../database/trip_temp_storage.dart';
import '../database/trip_database.dart';
// import 'dart:convert';

class TrackingScreen extends StatefulWidget {
  const TrackingScreen({super.key});

  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen> {
  final List<TripPoint> _points = [];
  final _locationService = LocationService();
  final _backgroundRepo = BackgroundLocationRepository();

  bool _isTracking = false;
  bool _isBackground = false;
  bool _tripExists = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _locationService.addListener(_onNewPoint);
    _backgroundRepo.addListener(_onNewPoint);

    // restore points and then sync actual running state
    _restoreTripState();

    _monitorPermissionChanges();

    // small post-frame sync to ensure UI matches running services on first display
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncRunningState());
  }

  @override
  void dispose() {
    _locationService.removeListener(_onNewPoint);
    _backgroundRepo.removeListener(_onNewPoint);
    super.dispose();
  }

  /// Sync UI flags with the actual running services and storage
  Future<void> _syncRunningState() async {
    try {
      final bgRunning = _backgroundRepo.isRunning;
      final fgRunning = _locationService.isTracking;
      final hasData = await TripTempStorage.hasData();

      // Only update if different to avoid unnecessary rebuilds
      if (!mounted) return;
      if (bgRunning != _isBackground ||
          (bgRunning || fgRunning) != _isTracking ||
          hasData != _tripExists) {
        setState(() {
          _isBackground = bgRunning;
          _isTracking = bgRunning || fgRunning;
          _tripExists = hasData;
        });
      }
    } catch (e) {
      // debugPrint('⚠️ _syncRunningState error: $e');
    }
  }

  Future<void> _restoreTripState() async {
    setState(() => _isLoading = true);
    final hasData = await TripTempStorage.hasData();
    if (!hasData) {
      setState(() => _isLoading = false);
      return;
    }

    final savedPoints = await TripTempStorage.getPoints();
    final wasBgTracking = await TripTempStorage.wasBackgroundTrackingActive();

    setState(() {
      _points.addAll(savedPoints);
      _tripExists = true;
      _isLoading = false;
    });

    // print("♻️ Restored ${savedPoints.length} points. BG tracking active: $wasBgTracking");

    // ✅ If background tracking was active before app kill → auto resume it
    final perm = await PermissionService.checkAndRequest();
    if (wasBgTracking && perm == LocationPermission.always) {
      await _backgroundRepo.start();
      setState(() {
        _isTracking = true;
        _isBackground = true;
      });
      // print("🚀 Auto-resumed BACKGROUND tracking after app restart");
    } else {
      setState(() {
        _isTracking = false;
        _isBackground = false;
      });
      // print("⏸ Restored trip points (no auto background resume)");
    }
  }


  void _monitorPermissionChanges() {
    PermissionService.watchPermissionChanges().listen((perm) async {
      // If not tracking, ignore
      if (!_isTracking) return;

      if (perm == LocationPermission.always && !_isBackground) {
        await _locationService.stopTracking();
        await _backgroundRepo.start();
        setState(() {
          _isBackground = true;
          _isTracking = true;
        });
        // print('🔄 Switched to BACKGROUND tracking');
      } else if (perm == LocationPermission.whileInUse && _isBackground) {
        await _backgroundRepo.stop();
        await _locationService.startTracking();
        setState(() {
          _isBackground = false;
          _isTracking = true;
        });
        // print('🔄 Switched to FOREGROUND tracking');
      }
    });
  }

  /// 🧭 Called when LocationService / Background repo emits a new point
  Future<void> _onNewPoint(LatLng point) async {
    // Find the latest TripPoint from storage and append if new
    final allPoints = await TripTempStorage.getPoints();
    if (!mounted) return;
    if (allPoints.isNotEmpty && (_points.isEmpty || allPoints.last.lat != _points.last.lat || allPoints.last.lng != _points.last.lng)) {
      setState(() => _points.add(allPoints.last));
    }
  }

  /// ▶️ Start trip
  Future<void> _start() async {
    final perm = await PermissionService.checkAndRequest();

    if (perm == LocationPermission.always) {
      await _backgroundRepo.start();
      await TripTempStorage.saveBackgroundTrackingState(true);
      // After start, sync UI from real repo state
      await _syncRunningState();

      // Ensure flags reflect background mode
      setState(() {
        _isTracking = true;
        _isBackground = true;
        _tripExists = true;
      });

      // print('✅ Started background tracking');
    } else if (perm == LocationPermission.whileInUse) {
      // listener already registered; start stream
      await _locationService.startTracking();

      await _syncRunningState();

      setState(() {
        _isTracking = true;
        _isBackground = false;
        _tripExists = true;
      });
      // print('✅ Started foreground tracking');
    } else {
      // print('❌ Location permission not granted');
    }
  }

  /// ⏸ Pause tracking
  Future<void> _pause() async {
    // stop both; whichever is running will be stopped inside those methods
    await _locationService.stopTracking();
    await _backgroundRepo.stop();

    // sync flags with real state
    await _syncRunningState();

    // ensure UI shows paused
    setState(() => _isTracking = false);

    // print('⏸ Tracking paused');
  }

  /// ▶️ Resume tracking
  Future<void> _resume() async {
    // check actual mode we want to resume in by querying current permission
    final perm = await PermissionService.checkAndRequest();

    if (perm == LocationPermission.always) {
      await _backgroundRepo.start();
      setState(() {
        _isBackground = true;
        _isTracking = true;
      });
      // print('▶️ Resumed background tracking');
    } else if (perm == LocationPermission.whileInUse) {
      await _locationService.startTracking();
      setState(() {
        _isBackground = false;
        _isTracking = true;
      });
      // print('▶️ Resumed foreground tracking');
    }
  }

  /// 🛑 Stop trip completely
  Future<void> _stop() async {
    // Show saving dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 16),
            const Text('Saving trip...'),
          ],
        ),
      ),
    );

    // stop both to be safe
    await _locationService.stopTracking();
    await _backgroundRepo.stop();
    await TripTempStorage.clearBackgroundTrackingState();

    // Save trip to database if there are points
    if (_points.isNotEmpty) {
      await TripDatabase.insertTripPointsWithMeta(_points);
    }

    // clear persisted data
    await TripTempStorage.clear();

    // sync state and clear UI
    await _syncRunningState();
    setState(() {
      _points.clear();
      _isTracking = false;
      _isBackground = false;
      _tripExists = false;
    });
    // print('🛑 Trip stopped, saved to DB, and temp data cleared');

    // Navigate to trip list
    if (mounted) {
      Navigator.of(context).pop(); // close saving dialog
      Navigator.of(context).pushNamedAndRemoveUntil('/trips', (route) => false);
    }
  }

  /// 🧩 UI Helper — Get last 3 points for display
  List<TripPoint> get _lastThreePoints {
    if (_points.length <= 3) return _points.reversed.toList();
    return _points.sublist(_points.length - 3).reversed.toList();
  }

  @override
  Widget build(BuildContext context) {
    // Ensure we re-sync after build (use a single post-frame call to avoid races).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncRunningState();
    });

    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Smart Tracking')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            MapPreview(points: _points.map((p) => p.latLng).toList(), height: 360),
            const SizedBox(height: 16),

            // 📍 Tracking status text
            Text(
              _isTracking
                  ? _isBackground
                      ? '🛰 Background Tracking ON'
                      : '📱 Foreground Tracking ON'
                  : _tripExists
                      ? '⏸ Tracking Paused'
                      : 'Tracking OFF',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),

            const SizedBox(height: 16),

            // 🎛 Buttons Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton(
                  onPressed: (!_isTracking && !_tripExists) ? _start : null,
                  child: const Text('Start'),
                ),
                ElevatedButton(
                  onPressed: (!_isTracking && _tripExists) ? _resume : null,
                  child: const Text('Resume'),
                ),
                ElevatedButton(
                  onPressed: _isTracking ? _pause : null,
                  child: const Text('Pause'),
                ),
                ElevatedButton(
                  onPressed: _tripExists ? _stop : null,
                  child: const Text('Stop'),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // 📊 Points summary
            if (_tripExists)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "📍 Points tracked: ${_points.length}",
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ..._lastThreePoints.map(
                    // (p) => Text("• (${p.lat.toStringAsFixed(5)}, ${p.lng.toStringAsFixed(5)})  |  ${p.timestamp.toLocal().toIso8601String().substring(11,19)}  |  acc: ${p.accuracy?.toStringAsFixed(1) ?? '-'}m  |  speed: ${p.speed?.toStringAsFixed(1) ?? '-'} m/s"),
                    (p) => Text("• (${p.lat.toStringAsFixed(5)}, ${p.lng.toStringAsFixed(5)})"),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
