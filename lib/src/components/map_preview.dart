import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';

class MapPreview extends StatefulWidget {
  final List<LatLng> points;
  final double height;

  const MapPreview({
    super.key,
    required this.points,
    this.height = 400,
  });

  @override
  State<MapPreview> createState() => _MapPreviewState();
}

class _MapPreviewState extends State<MapPreview> {
  GoogleMapController? _controller;
  bool _showAllPoints = false; // 👁 toggle flag

  /// Polyline showing main path
  Set<Polyline> get _polylines => {
        if (widget.points.isNotEmpty)
          Polyline(
            polylineId: const PolylineId('route'),
            points: widget.points,
            width: 5,
            color: Colors.blueAccent,
          ),
      };

  /// Start and End markers
  Set<Marker> get _markers {
    final markers = <Marker>{};
    final points = widget.points;
    if (points.isNotEmpty) {
      markers.add(
        Marker(
          markerId: const MarkerId('start'),
          position: points.first,
          infoWindow: const InfoWindow(title: 'Start'),
        ),
      );
      if (points.length > 1) {
        markers.add(
          Marker(
            markerId: const MarkerId('end'),
            position: points.last,
            infoWindow: const InfoWindow(title: 'End'),
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueBlue,
            ),
          ),
        );
      }
    }
    return markers;
  }

  /// 🟦 Small circle dots for each point (instead of markers)
  Set<Circle> get _circles {
    if (!_showAllPoints || widget.points.isEmpty) return {};
    final circles = <Circle>{};

    for (int i = 0; i < widget.points.length; i++) {
      circles.add(
        Circle(
          circleId: CircleId('dot_$i'),
          center: widget.points[i],
          radius: 1, // meters — tiny dot
          fillColor: const Color.fromARGB(255, 226, 221, 221).withOpacity(0.9),
          strokeColor: const Color.fromARGB(255, 226, 221, 221), 
        ),
      );
    }
    return circles;
  }

  Future<void> _moveToCurrentLocation() async {
    if (_controller == null) return;

    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enable location services.")),
      );
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever ||
        permission == LocationPermission.denied) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Location permission denied.")),
      );
      return;
    }

    final position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
    final currentLatLng = LatLng(position.latitude, position.longitude);
    await _controller!.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: currentLatLng, zoom: 16),
      ),
    );
  }

  Future<void> _autoFollow() async {
    if (_controller == null || widget.points.isEmpty) return;
    final latest = widget.points.last;
    await _controller!.animateCamera(CameraUpdate.newLatLng(latest));
  }

  @override
  void didUpdateWidget(covariant MapPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.points.length != oldWidget.points.length &&
        widget.points.isNotEmpty) {
      _autoFollow();
    }
  }

  @override
  Widget build(BuildContext context) {
    final initialPos = widget.points.isNotEmpty
        ? widget.points.first
        : const LatLng(24.8607, 67.0011); // Default Karachi

    return SizedBox(
      height: widget.height,
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: GoogleMap(
              initialCameraPosition:
                  CameraPosition(target: initialPos, zoom: 15),
              markers: _markers,
              polylines: _polylines,
              circles: _circles, // 🟦 add circles layer
              onMapCreated: (c) => _controller = c,
              myLocationEnabled: true,
              myLocationButtonEnabled: false,
              compassEnabled: true,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
            ),
          ),

          // 🧭 Move to current location
          Positioned(
            right: 12,
            bottom: 12,
            child: FloatingActionButton(
              heroTag: "center_location",
              mini: true,
              backgroundColor: Colors.white,
              onPressed: _moveToCurrentLocation,
              child: const Icon(Icons.my_location, color: Colors.blue),
            ),
          ),

          // 👁 Toggle Show/Hide small dots
          Positioned(
            right: 12,
            top: 12,
            child: FloatingActionButton(
              heroTag: "show_points",
              mini: true,
              backgroundColor: Colors.white,           
              onPressed: () {
                setState(() => _showAllPoints = !_showAllPoints);
              },
              child: Icon(
                _showAllPoints ? Icons.blur_off : Icons.blur_on,
                color: Colors.blue,
              ),
              tooltip:
                  _showAllPoints ? "Hide Points" : "Show All Points (Dots)",
            ),
          ),
        ],
      ),
    );
  }
}
