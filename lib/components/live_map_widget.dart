import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import '../services/routing_service.dart';
import 'evacuation_route_map.dart';
import 'sensor_details_page.dart';

class LiveMapWidget extends StatefulWidget {
  final double? userLat;
  final double? userLng;
  final List<Map<String, dynamic>> sensors;
  final List<Map<String, dynamic>> evacuationCenters;

  const LiveMapWidget({
    required this.sensors,
    required this.evacuationCenters,
    this.userLat,
    this.userLng,
    super.key,
  });

  @override
  State<LiveMapWidget> createState() => _LiveMapWidgetState();
}

class _LiveMapWidgetState extends State<LiveMapWidget> {
  late MapController _mapController;
  final LatLng _center = const LatLng(
    11.04683,
    124.00093545308404,
  ); // Bogo City, Cebu coordinates

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.map, color: Colors.blue[700], size: 20),
            const SizedBox(width: 8),
            Text(
              'Live Map',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.blue[900],
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.location_on, size: 12, color: Colors.green[700]),
                  const SizedBox(width: 4),
                  Text(
                    'BOGO CITY, CEBU',
                    style: GoogleFonts.nunito(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Colors.green[700],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          height: 200,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.blue.withValues(alpha: 0.1),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _center,
                initialZoom: 14.0,
                minZoom: 8.0,
                maxZoom: 18.0,
              ),
              children: [
                // OpenStreetMap tiles
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.bantaybaha',
                  maxZoom: 18,
                ),

                // User location marker removed - only showing sensors and evacuation centers

                // Sensor markers (simple small circles)
                MarkerLayer(
                  markers: widget.sensors
                      .where(
                        (sensor) =>
                            sensor['lat'] != null &&
                            sensor['lng'] != null &&
                            sensor['waterLevel'] != null,
                      )
                      .map((sensor) {
                        final waterLevel = (sensor['waterLevel'] as num)
                            .toDouble();
                        Color markerColor = _getWaterLevelColor(waterLevel);

                        return Marker(
                          point: LatLng(
                            (sensor['lat'] as num).toDouble(),
                            (sensor['lng'] as num).toDouble(),
                          ),
                          width: 80,
                          height: 80,
                          child: GestureDetector(
                            onTap: () => _showSensorInfo(sensor),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // Radial waves background
                                RadialWavesWidget(waveColor: markerColor),
                                // Sensor marker
                                Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    color: markerColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: markerColor.withValues(
                                          alpha: 0.4,
                                        ),
                                        blurRadius: 4,
                                        offset: const Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      })
                      .toList(),
                ),

                // Evacuation center markers (house icons)
                MarkerLayer(
                  markers: widget.evacuationCenters
                      .where(
                        (center) =>
                            center['latitude'] != null &&
                            center['longitude'] != null,
                      )
                      .map((center) {
                        return Marker(
                          point: LatLng(
                            (center['latitude'] as num).toDouble(),
                            (center['longitude'] as num).toDouble(),
                          ),
                          child: GestureDetector(
                            onTap: () => _showEvacuationCenterInfo(center),
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.blue[600],
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.blue.withValues(alpha: 0.4),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.home,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                        );
                      })
                      .toList(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Map legend
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey[50],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey[200]!),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Legend',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[800],
                ),
              ),
              const SizedBox(height: 8),
              Column(
                children: [
                  Row(
                    children: [
                      _buildLegendItem(
                        Icons.home,
                        'Evacuation Center',
                        Colors.blue[600]!,
                      ),
                      const SizedBox(width: 16),
                      _buildLegendItem(
                        Icons.radio_button_checked,
                        'Safe',
                        Colors.green[600]!,
                      ),
                      const SizedBox(width: 16),
                      _buildLegendItem(
                        Icons.radio_button_checked,
                        'Low',
                        Colors.blue[600]!,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _buildLegendItem(
                        Icons.radio_button_checked,
                        'Medium',
                        Colors.yellow[600]!,
                      ),
                      const SizedBox(width: 16),
                      _buildLegendItem(
                        Icons.radio_button_checked,
                        'High',
                        Colors.orange[600]!,
                      ),
                      const SizedBox(width: 16),
                      _buildLegendItem(
                        Icons.radio_button_checked,
                        'Critical',
                        Colors.red[600]!,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLegendItem(IconData icon, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.nunito(fontSize: 12, color: Colors.grey[700]),
        ),
      ],
    );
  }

  void _showSensorInfo(Map<String, dynamic> sensor) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          sensor['name'] ?? 'Sensor',
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInfoRow(
              'Status',
              (sensor['status'] ?? 'Unknown').toUpperCase(),
            ),
            _buildInfoRow('Water Level', '${sensor['waterLevel'] ?? 'N/A'} cm'),
            _buildInfoRow(
              'Rain Precipitation',
              '${sensor['rainPrecipitation'] ?? 'N/A'} mm',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => SensorDetailsPage(sensor: sensor),
                ),
              );
            },
            child: const Text('View Details'),
          ),
        ],
      ),
    );
  }

  Future<void> _showEvacuationCenterInfo(Map<String, dynamic> center) async {
    final distanceText = await _getRouteDistanceFromUser(center);
    if (!mounted) return;
    final imageUrl = center['imageUrl'] as String?;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (imageUrl != null && imageUrl.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: double.infinity,
                  height: 160,
                  margin: const EdgeInsets.only(bottom: 12),
                  color: Colors.grey[200],
                  child: Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Center(
                      child: Icon(
                        Icons.image_not_supported,
                        color: Colors.grey[500],
                      ),
                    ),
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return const Center(child: CircularProgressIndicator());
                    },
                  ),
                ),
              ),
            Text(
              center['name'] ?? center['location'] ?? 'Evacuation Center',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInfoRow(
              'Coordinates',
              '${center['latitude'] ?? 'N/A'}, ${center['longitude'] ?? 'N/A'}',
            ),
            _buildInfoRow('Distance', distanceText),
            _buildInfoRow('Date Added', center['date'] ?? 'N/A'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          ElevatedButton(
            onPressed: () {
              final userLat = widget.userLat;
              final userLng = widget.userLng;
              final centerLat = center['latitude'];
              final centerLng = center['longitude'];

              if (userLat == null ||
                  userLng == null ||
                  centerLat == null ||
                  centerLng == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'User or center coordinates unavailable for routing.',
                    ),
                  ),
                );
                return;
              }

              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => EvacuationRouteMapPage(
                    start: LatLng(userLat, userLng),
                    destination: LatLng(
                      (centerLat as num).toDouble(),
                      (centerLng as num).toDouble(),
                    ),
                    destinationName:
                        center['name'] ??
                        center['location'] ??
                        'Evacuation Center',
                  ),
                ),
              );
            },
            child: const Text('Route'),
          ),
        ],
      ),
    );
  }

  Future<String> _getRouteDistanceFromUser(Map<String, dynamic> center) async {
    final userLat = widget.userLat;
    final userLng = widget.userLng;
    final centerLat = center['latitude'];
    final centerLng = center['longitude'];

    if (userLat == null ||
        userLng == null ||
        centerLat == null ||
        centerLng == null) {
      return 'N/A';
    }

    try {
      final route = await RoutingService.getRoute(
        start: LatLng(userLat, userLng),
        end: LatLng(
          (centerLat as num).toDouble(),
          (centerLng as num).toDouble(),
        ),
        profile: 'driving-car',
      );

      return '${route.distanceKm.toStringAsFixed(2)} km';
    } catch (e) {
      return 'N/A';
    }
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label: ',
            style: GoogleFonts.nunito(
              fontWeight: FontWeight.w600,
              color: Colors.grey[700],
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.nunito(color: Colors.grey[800]),
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }

  Color _getWaterLevelColor(double waterLevel) {
    if (waterLevel >= 40) {
      return Colors.red[600]!; // CRITICAL
    } else if (waterLevel >= 30) {
      return Colors.orange[600]!; // HIGH
    } else if (waterLevel >= 20) {
      return Colors.yellow[600]!; // MEDIUM
    } else if (waterLevel >= 10) {
      return Colors.green[600]!; // LOW
    } else {
      return Colors.green[600]!; // SAFE
    }
  }
}

class RadialWavesWidget extends StatefulWidget {
  final Color waveColor;
  final double size;

  const RadialWavesWidget({
    required this.waveColor,
    this.size = 60.0,
    super.key,
  });

  @override
  State<RadialWavesWidget> createState() => _RadialWavesWidgetState();
}

class _RadialWavesWidgetState extends State<RadialWavesWidget>
    with TickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );
    _animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
    _animationController.repeat();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return CustomPaint(
          size: Size(widget.size, widget.size),
          painter: RadialWavesPainter(
            animationValue: _animation.value,
            waveColor: widget.waveColor,
          ),
        );
      },
    );
  }
}

class RadialWavesPainter extends CustomPainter {
  final double animationValue;
  final Color waveColor;

  RadialWavesPainter({required this.animationValue, required this.waveColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.width / 2;

    // Draw multiple waves
    for (int i = 0; i < 3; i++) {
      final waveProgress = (animationValue + i * 0.33) % 1.0;
      final radius = maxRadius * waveProgress;
      final opacity = (1.0 - waveProgress) * 0.6;

      if (radius > 0) {
        final paint = Paint()
          ..color = waveColor.withValues(alpha: opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0;

        canvas.drawCircle(center, radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return true;
  }
}
