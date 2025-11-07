import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart'; // 👈 for location permission check
import '../database/trip_database.dart';
import 'tracking_screen.dart'; // 👈 add this import

class TripListScreen extends StatefulWidget {
  const TripListScreen({super.key});

  @override
  State<TripListScreen> createState() => _TripListScreenState();
}

class _TripListScreenState extends State<TripListScreen> {
  late Future<List<Map<String, dynamic>>> _tripsFuture;

  @override
  void initState() {
    super.initState();
    _tripsFuture = TripDatabase.getTrips();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh trips every time the screen is shown
    _tripsFuture = TripDatabase.getTrips();
    setState(() {});
  }

  // 🧠 Helper to format values
  String _formatDate(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;

    final y = dt.year;
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');

    // Example: 2025-11-04, (04:32)
    return "$y-$m-$d, ($h:$min)";
  }

  String _formatDistance(num? meters) {
    if (meters == null) return '-';
    final km = meters / 1000;
    return "${km.toStringAsFixed(2)} km";
  }

  String _formatDuration(num? seconds) {
    if (seconds == null) return '-';
    final min = (seconds ~/ 60);
    final sec = (seconds % 60).toString().padLeft(2, '0');
    return "$min min $sec sec";
  }

  /// 🧭 Handle Tracking Navigation
  Future<void> _handleTrackingNavigation(BuildContext context) async {
    final permission = await Geolocator.checkPermission();

    // ✅ Any permission allowed → navigate
    if (permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const TrackingScreen()),
      );
      return;
    }

    // ❌ No permission → show dialog
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Location Permission Required'),
        content: const Text(
          'To start tracking, you need to allow location permission for Trip Tracker.\n\n'
          'Allow "All the time" if you want background tracking feature.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await Geolocator.openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Your Trips')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _tripsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.directions_walk, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text('No trips yet!',
                      style: TextStyle(
                          fontSize: 20,
                          color: Colors.grey[600],
                          fontWeight: FontWeight.w500)),
                  const SizedBox(height: 8),
                  Text('Start a new trip to see it here.',
                      style: TextStyle(color: Colors.grey[500])),
                  const SizedBox(height: 70),
                ],
              ),
            );
          }
          
          final trips = snapshot.data!;
          return ListView.separated(
            itemCount: trips.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final trip = trips[index];
              final date = _formatDate(trip['date'] ?? '');
              final distance = _formatDistance(trip['distance']);
              final duration = _formatDuration(trip['duration']);
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: Color.fromARGB(255, 189, 194, 228),
                  child: Icon(Icons.route, color: Color.fromARGB(255, 65, 83, 214)),
                ),
                title: Text('Trip on $date',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('$distance | $duration'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Color.fromARGB(255, 65, 83, 214)),
                onTap: () =>
                    Navigator.pushNamed(context, '/tripDetail', arguments: trip),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _handleTrackingNavigation(context),
        child: const Icon(Icons.add_location_alt),
      ),
    );
  }
}
