import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:path_provider/path_provider.dart';
// import 'package:permission_handler/permission_handler.dart';
import '../components/map_preview.dart';
import '../database/trip_database.dart';

class TripDetailScreen extends StatefulWidget {
  const TripDetailScreen({super.key});

  @override
  State<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends State<TripDetailScreen> {
  late Map trip;
  List<LatLng> _points = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    trip = ModalRoute.of(context)?.settings.arguments as Map? ?? {};
    _loadTripPoints();
  }

  void _loadTripPoints() {
    final pointsData = trip['points'];
    if (pointsData is String) {
      try {
        final decoded = jsonDecode(pointsData) as List;
        _points = decoded
            .map((e) => LatLng(e['lat'] as double, e['lng'] as double))
            .toList();
      } catch (e) {
        // print('⚠️ Failed to parse trip points: $e');
      }
    } else if (pointsData is List) {
      _points = pointsData
          .map((e) => LatLng(e['lat'] as double, e['lng'] as double))
          .toList();
    }
  }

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

  Future<void> _exportToCSV() async {
    try {
      final buffer = StringBuffer();
      buffer.writeln('Date,Distance,Duration');
      buffer.writeln('${trip['date']},${trip['distance']},${trip['duration']}');
      buffer.writeln('');
      buffer.writeln('Latitude,Longitude');
      for (final p in _points) {
        buffer.writeln('${p.latitude},${p.longitude}');
      }

      Directory? dir;
      if (Platform.isAndroid) {
        dir = await getDownloadsDirectory();
        dir ??= await getExternalStorageDirectory();
      } else {
        dir = await getApplicationDocumentsDirectory();
      }

      if (dir == null) throw Exception("Unable to get storage directory");

      final fileName = 'trip_${DateTime.now().millisecondsSinceEpoch}.csv';
      final filePath = '${dir.path}/$fileName';
      final file = File(filePath);
      await file.writeAsString(buffer.toString());

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ Trip exported'),
          duration: const Duration(seconds: 4),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ Failed to export: $e')),
      );
    }
  }



  Future<void> _deleteTrip() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Trip?'),
        content: const Text('Are you sure you want to delete this trip? This action cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: const Color.fromARGB(255, 157, 168, 230)),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await TripDatabase.deleteTrip(trip['id']);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('🗑 Trip deleted successfully')),
        );
        Navigator.of(context).pushNamedAndRemoveUntil('/trips', (route) => false);
        // Navigator.pop(context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final date = _formatDate(trip['date'] ?? '');
    final distance = _formatDistance(trip['distance']);
    final duration = _formatDuration(trip['duration']);

    return Scaffold(
      appBar: AppBar(title: const Text('Trip Details')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            MapPreview(points: _points, height: 360),
            const SizedBox(height: 20),

            // 📊 Trip info card
            SizedBox(
              width: double.infinity,
              child: Card(
                elevation: 3,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('📅 Date', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[700])),
                      Text(date, style: const TextStyle(fontSize: 16)),
                      const SizedBox(height: 10),
                      Text('📏 Distance', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[700])),
                      Text(distance, style: const TextStyle(fontSize: 16)),
                      const SizedBox(height: 10),
                      Text('⏱ Duration', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[700])),
                      Text(duration, style: const TextStyle(fontSize: 16)),
                    ],
                  ),
                ),
              ),
            ),

            const Spacer(),

            // 🔘 Buttons Row
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _deleteTrip,
                    icon: const Icon(Icons.delete_outline),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color.fromARGB(255, 157, 168, 230),
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    label: const Text('Delete Trip'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _points.isNotEmpty ? _exportToCSV : null,
                    icon: const Icon(Icons.file_download),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    label: const Text('Export CSV'),
                  ),
                ),
                const SizedBox(height: 80),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
