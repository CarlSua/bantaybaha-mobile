import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';

import '../services/location_service.dart';
import '../services/routing_service.dart';
// import 'package:firebase_storage/firebase_storage.dart'; // Removed to avoid CORS issues

class EvacuationRouteMapPage extends StatefulWidget {
  final LatLng start;
  final LatLng destination;
  final String destinationName;
  final String? destinationImageUrl;

  const EvacuationRouteMapPage({
    super.key,
    required this.start,
    required this.destination,
    required this.destinationName,
    this.destinationImageUrl,
  });

  @override
  State<EvacuationRouteMapPage> createState() => _EvacuationRouteMapPageState();
}

class _EvacuationRouteMapPageState extends State<EvacuationRouteMapPage> {
  List<LatLng> routePoints = [];
  List<RouteStep> routeSteps = [];
  double? distanceKm;
  int? durationMin;
  bool isLoading = true;
  String? error;
  String selectedProfile = 'driving-car';
  MapController mapController = MapController();
  LatLng? currentUserLocation;
  String? resolvedImageUrl;

  @override
  void initState() {
    super.initState();
    currentUserLocation = widget.start;
    // Delay route generation to ensure map is ready
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _resolveImageAndGenerate();
    });
  }

  Future<void> _resolveImageAndGenerate() async {
    // Skip image loading to avoid CORS issues
    setState(() {
      resolvedImageUrl = null;
    });
    _updateUserLocationAndGenerateRoute();
  }

  void _updateUserLocationAndGenerateRoute() async {
    try {
      // Always fetch the user's current location
      final userLocation = await LocationService.getUserLocation();

      // Handle nullable values from location service
      final latitude = userLocation['latitude'];
      final longitude = userLocation['longitude'];

      if (latitude != null && longitude != null) {
        final userLatLng = LatLng(latitude, longitude);

        setState(() {
          currentUserLocation = userLatLng;
        });
        _generateRoute();
      } else {
        // Fallback to widget.start if location values are null
        setState(() {
          currentUserLocation = widget.start;
        });
        _generateRoute();
      }
    } catch (e) {
      // Fallback to widget.start if location service fails
      setState(() {
        currentUserLocation = widget.start;
      });
      _generateRoute();
    }
  }

  Future<void> _generateRoute() async {
    setState(() {
      isLoading = true;
      error = null;
    });
    try {
      final profile = selectedProfile;
      final result = await RoutingService.getRoute(
        start: currentUserLocation!,
        end: widget.destination,
        profile: profile,
      );

      // Build steps from OSRM response if available
      final List<RouteStep> steps = [];
      final osrmSteps = result.steps;
      if (osrmSteps != null) {
        for (int i = 0; i < osrmSteps.length; i++) {
          final s = osrmSteps[i];
          final instruction =
              (s['maneuver']?['instruction'] ?? s['name'] ?? 'Continue')
                  .toString();
          final distance = (s['distance'] as num?)?.toDouble() ?? 0.0;
          final duration = (s['duration'] as num?)?.toDouble() ?? 0.0;
          steps.add(
            RouteStep(
              instruction: instruction,
              distance: distance / 1000.0, // km
              duration: duration, // seconds
              wayPoints: const [],
            ),
          );
        }
      }

      setState(() {
        routePoints = result.points;
        routeSteps = steps;
        distanceKm = result.distanceKm;
        durationMin = result.durationMin.round();
        isLoading = false;
      });

      // Fit map to show entire route after a short delay
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted && routePoints.isNotEmpty) {
          _fitMapToRoute(routePoints);
        }
      });
    } catch (e) {
      setState(() {
        error = 'Failed to fetch route: $e';
        isLoading = false;
      });
    }
  }

  void _fitMapToRoute(List<LatLng> points) {
    if (points.length < 2) return;

    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLng = points.first.longitude;
    double maxLng = points.first.longitude;

    for (final point in points) {
      minLat = min(minLat, point.latitude);
      maxLat = max(maxLat, point.latitude);
      minLng = min(minLng, point.longitude);
      maxLng = max(maxLng, point.longitude);
    }

    // Add padding
    const padding = 0.01; // degrees
    minLat -= padding;
    maxLat += padding;
    minLng -= padding;
    maxLng += padding;

    // Calculate center and zoom
    final center = LatLng((minLat + maxLat) / 2, (minLng + maxLng) / 2);

    // Calculate appropriate zoom level
    final latDiff = maxLat - minLat;
    final lngDiff = maxLng - minLng;
    final maxDiff = max(latDiff, lngDiff);

    double zoom = 14.0;
    if (maxDiff > 0.1) zoom = 10.0;
    if (maxDiff > 0.5) zoom = 8.0;
    if (maxDiff > 1.0) zoom = 6.0;

    if (mounted) {
      mapController.move(center, zoom);
    }
  }

  // Route profile selection removed per requirements

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Route to ${widget.destinationName}',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        backgroundColor: const Color(0xFF1976D2),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _updateUserLocationAndGenerateRoute,
            tooltip: 'Refresh Route with Current Location',
          ),
        ],
      ),
      body: isLoading
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Calculating best route...'),
                ],
              ),
            )
          : error != null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 64),
                  const SizedBox(height: 16),
                  Text(
                    'Route Error',
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    style: const TextStyle(color: Colors.red),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _updateUserLocationAndGenerateRoute,
                    child: const Text('Try Again with Current Location'),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                // Summary Header (always visible)
                Container(
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.blue[200]!),
                  ),
                  child: Row(
                    children: [
                      // Image thumbnail
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: Colors.white,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Icon(
                          Icons.location_city,
                          color: Colors.blue[700],
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Text info
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.destinationName,
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Colors.blue[900],
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(
                                  Icons.route,
                                  size: 16,
                                  color: Colors.blue[700],
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  distanceKm != null
                                      ? '${distanceKm!.toStringAsFixed(1)} km'
                                      : '... km',
                                  style: GoogleFonts.nunito(
                                    fontSize: 13,
                                    color: Colors.blueGrey[700],
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Icon(
                                  Icons.access_time,
                                  size: 16,
                                  color: Colors.orange[700],
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  durationMin != null
                                      ? '$durationMin min'
                                      : '... min',
                                  style: GoogleFonts.nunito(
                                    fontSize: 13,
                                    color: Colors.blueGrey[700],
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Map - This is the key part that must work
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey[300]!),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Stack(
                        children: [
                          // The actual map
                          FlutterMap(
                            mapController: mapController,
                            options: MapOptions(
                              initialCenter: currentUserLocation!,
                              initialZoom: 14.0,
                              onMapReady: () {
                                debugPrint('Map is ready!');
                                if (routePoints.isNotEmpty) {
                                  _fitMapToRoute(routePoints);
                                }
                              },
                            ),
                            children: [
                              // OpenStreetMap tiles
                              TileLayer(
                                urlTemplate:
                                    'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                                userAgentPackageName: 'com.example.bantaybaha',
                                maxZoom: 18,
                                minZoom: 1,
                              ),
                              // Route line
                              if (routePoints.isNotEmpty)
                                PolylineLayer(
                                  polylines: [
                                    Polyline(
                                      points: routePoints,
                                      color: Colors.red[600]!,
                                      strokeWidth: 8.0,
                                    ),
                                  ],
                                ),
                              // Markers
                              MarkerLayer(
                                markers: [
                                  // User location marker
                                  if (currentUserLocation != null)
                                    Marker(
                                      point: currentUserLocation!,
                                      child: Container(
                                        width: 30,
                                        height: 30,
                                        decoration: BoxDecoration(
                                          color: Colors.blue[600],
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 2,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withValues(
                                                alpha: 0.3,
                                              ),
                                              blurRadius: 4,
                                              offset: const Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                        child: const Icon(
                                          Icons.my_location,
                                          color: Colors.white,
                                          size: 16,
                                        ),
                                      ),
                                    ),
                                  // Destination marker
                                  Marker(
                                    point: widget.destination,
                                    child: Container(
                                      width: 30,
                                      height: 30,
                                      decoration: BoxDecoration(
                                        color: Colors.red[600],
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 2,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: 0.3,
                                            ),
                                            blurRadius: 4,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: const Icon(
                                        Icons.location_on,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),

                          // Turn-by-turn directions button
                          Positioned(
                            bottom: 16,
                            right: 16,
                            child: FloatingActionButton(
                              onPressed: () => _showTurnByTurnDirections(),
                              backgroundColor: Colors.blue[600],
                              child: const Icon(
                                Icons.directions,
                                color: Colors.white,
                              ),
                            ),
                          ),

                          // Map loading indicator overlay
                          if (isLoading)
                            Container(
                              color: Colors.black.withValues(alpha: 0.3),
                              child: const Center(
                                child: CircularProgressIndicator(
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.white,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  void _showTurnByTurnDirections() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        builder: (context, scrollController) => Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.directions, color: Colors.blue[700], size: 28),
                  const SizedBox(width: 12),
                  Text(
                    'Turn-by-Turn Directions',
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: 16),
              Expanded(
                child: routeSteps.isEmpty
                    ? Center(
                        child: Text(
                          'No detailed directions available',
                          style: GoogleFonts.nunito(
                            fontSize: 16,
                            color: Colors.grey[600],
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: scrollController,
                        itemCount: routeSteps.length,
                        itemBuilder: (context, index) {
                          final step = routeSteps[index];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.grey[50],
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey[200]!),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: Colors.blue[100],
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: Text(
                                      '${index + 1}',
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w600,
                                        color: Colors.blue[700],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        step.instruction,
                                        style: GoogleFonts.nunito(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.directions,
                                            size: 16,
                                            color: Colors.grey[600],
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '${step.distance.toStringAsFixed(1)} km',
                                            style: GoogleFonts.nunito(
                                              fontSize: 14,
                                              color: Colors.grey[600],
                                            ),
                                          ),
                                          const SizedBox(height: 16),
                                          Icon(
                                            Icons.access_time,
                                            size: 16,
                                            color: Colors.grey[600],
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '${(step.duration / 60).round()} min',
                                            style: GoogleFonts.nunito(
                                              fontSize: 14,
                                              color: Colors.grey[600],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RouteStep {
  final String instruction;
  final double distance;
  final double duration;
  final List<int> wayPoints;

  RouteStep({
    required this.instruction,
    required this.distance,
    required this.duration,
    required this.wayPoints,
  });
}
