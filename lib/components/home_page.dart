// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:convert';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../core/utils/water_pressure_utils.dart';
import '../services/fcm_service.dart';
import '../services/firebase_reports_service.dart';
import '../services/location_service.dart';
import '../services/realtime_database_service.dart';
import '../utils/rain_utils.dart';
import '../utils/water_level_utils.dart';
import 'emergency_hotlines_modal.dart';
import 'evacuation_route_map.dart';
import 'live_map_widget.dart';
import 'location_permission_widget.dart';
import 'sensor_details_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<Map<String, dynamic>> sensors = [];
  List<Map<String, dynamic>> evacuationCenters = [];
  List<Map<String, dynamic>> floodReports = [];

  Map<String, dynamic>? weather;
  bool isLoadingWeather = true;
  String? weatherError;
  int _selectedIndex = 0;

  // Flood report unread tracking
  // ignore: unused_field
  int _unreadFloodReportCount = 0;
  int _lastViewedCreatedAtMs = 0;

  // Location and notification state
  bool _hasLocationPermission = false;
  double? _userLat;
  double? _userLng;
  bool _showLocationPermission = true;

  // Widget toggle state
  bool _showLiveMap = false;

  // RTDB live values
  DatabaseReference? _sensorsRef;
  StreamSubscription<DatabaseEvent>? _sensorsSub;
  DatabaseReference? _evacRef;

  // Water level monitoring for notifications
  final Map<String, double> _lastWaterLevels = {};
  final Map<String, bool> _notificationSent = {};
  // Rain precipitation monitoring
  final Map<String, double> _lastRainValues = {};
  final Map<String, bool> _rainNotificationSent = {};
  // Water pressure monitoring
  final Map<String, double> _lastPressureValues = {};
  final Map<String, bool> _pressureNotificationSent = {};
  StreamSubscription<DatabaseEvent>? _evacSub;
  // Firestore notifications stream
  StreamSubscription<List<Map<String, dynamic>>>? _reportsSub;

  @override
  void initState() {
    super.initState();
    fetchWeather();
    // Prompt for location when entering main page
    _checkLocationPermission();
    _initRealtimeDatabaseListener();
    _listenToFloodReports();
  }

  void _initRealtimeDatabaseListener() {
    try {
      _sensorsRef = RealtimeDatabaseService.ref('sensors');
      // Keep sensors path in sync for immediate real-time updates and offline cache
      _sensorsRef!.keepSynced(true);
      _sensorsSub = _sensorsRef!.onValue.listen((event) {
        try {
          final List<Map<String, dynamic>> liveSensors = [];

          double? parseNum(dynamic v) {
            if (v == null) return null;
            if (v is num) return v.toDouble();
            if (v is String) return double.tryParse(v);
            return null;
          }

          for (final child in event.snapshot.children) {
            final data = child.value as Map?;
            if (data == null) continue;
            final sensorId = child.key ?? 'unknown';
            final sensorLocation =
                (data['sensorLocation'] ?? data['sensorlocation'])
                    ?.toString() ??
                'Unknown Sensor';
            final statusRaw = data['status']?.toString() ?? '';
            final lat = parseNum(data['sensorlat']) ?? 0.0;
            final lng = parseNum(data['sensorlong']) ?? 0.0;
            final waterLevel = parseNum(data['waterlevel']) ?? 0.0;
            final rainPrec = parseNum(data['rainprecipitation']) ?? 0.0;
            final waterPress = parseNum(data['waterpressure']) ?? 0.0;

            final status = statusRaw.isNotEmpty
                ? statusRaw.toUpperCase()
                : (waterLevel >= 2.0
                      ? 'HIGH'
                      : (waterLevel >= 1.0 ? 'MEDIUM' : 'LOW'));

            // Monitor water level, rain, and pressure changes for notifications
            _monitorWaterLevel(sensorId, sensorLocation, waterLevel);
            _monitorRainPrecipitation(sensorId, sensorLocation, rainPrec);
            _monitorWaterPressure(sensorId, sensorLocation, waterPress);

            liveSensors.add({
              'id': sensorId,
              'name': sensorLocation,
              'lat': lat,
              'lng': lng,
              'waterLevel': waterLevel,
              'rainPrecipitation': rainPrec,
              'waterPressure': waterPress,
              'status': status,
            });
          }

          setState(() {
            sensors = liveSensors;
          });
        } catch (_) {}
      });

      _evacRef = RealtimeDatabaseService.ref('evacuationCenter');
      // Keep evacuation centers path in sync as well
      _evacRef!.keepSynced(true);
      _evacSub = _evacRef!.onValue.listen((event) {
        try {
          final List<Map<String, dynamic>> liveEvac = [];

          double? parseNum(dynamic v) {
            if (v == null) return null;
            if (v is num) return v.toDouble();
            if (v is String) return double.tryParse(v);
            return null;
          }

          for (final child in event.snapshot.children) {
            final data = child.value as Map?;
            if (data == null) continue;
            final location = data['location']?.toString() ?? 'Unknown Location';
            final lat = parseNum(data['lat']) ?? 0.0;
            final lng = parseNum(data['long']) ?? 0.0;
            final imageUrl = data['imageUrl']?.toString();
            final date = data['date']?.toString();

            liveEvac.add({
              'id': child.key,
              'name': location,
              'location': location,
              'latitude': lat,
              'longitude': lng,
              'imageUrl': imageUrl,
              'date': date,
            });
          }

          setState(() {
            evacuationCenters = liveEvac;
          });
        } catch (_) {}
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _sensorsSub?.cancel();
    _evacSub?.cancel();
    _reportsSub?.cancel();
    super.dispose();
  }

  Future<void> _checkLocationPermission() async {
    try {
      final hasPermission = await LocationService.requestLocationPermission(
        context,
      );
      if (hasPermission) {
        final location = await LocationService.getUserLocation();
        setState(() {
          _hasLocationPermission = true;
          _userLat = location['latitude'];
          _userLng = location['longitude'];
          _showLocationPermission = false;
        });
      }
    } catch (e) {
      // Handle error silently
    }
  }

  void _onLocationGranted() async {
    try {
      final location = await LocationService.getUserLocation();
      setState(() {
        _hasLocationPermission = true;
        _userLat = location['latitude'];
        _userLng = location['longitude'];
        _showLocationPermission = false;
      });
    } catch (e) {
      // Handle error silently
    }
  }

  void _listenToFloodReports() {
    _reportsSub?.cancel();
    _reportsSub = FirebaseReportsService.getFloodReportsStream().listen((
      reports,
    ) {
      int maxCreatedAtMs = 0;
      int unread = 0;
      for (final r in reports) {
        final int createdAtMs = (r['createdAtMs'] as num? ?? 0).toInt();
        if (createdAtMs > maxCreatedAtMs) {
          maxCreatedAtMs = createdAtMs;
        }
        if (createdAtMs > _lastViewedCreatedAtMs) {
          unread++;
        }
      }
      if (!mounted) return;
      setState(() {
        floodReports = reports;
        _unreadFloodReportCount = unread;
      });
    }, onError: (_) {});
  }

  int _getFloodReportCount() {
    // Count unread notifications by comparing to last viewed timestamp
    int latestViewed = _lastViewedCreatedAtMs;
    return floodReports
        .where((r) => (r['createdAtMs'] ?? 0) > latestViewed)
        .length;
  }

  // ignore: unused_element
  Future<void> _loadFloodReports() async {
    try {
      final reports = await FirebaseReportsService.getFloodReports();
      // Compute unread count based on last viewed timestamp
      int maxCreatedAtMs = 0;
      int unread = 0;
      for (final r in reports) {
        final int createdAtMs = (r['createdAtMs'] as num? ?? 0).toInt();
        if (createdAtMs > maxCreatedAtMs) {
          maxCreatedAtMs = createdAtMs;
        }
        if (createdAtMs > _lastViewedCreatedAtMs) {
          unread++;
        }
      }

      setState(() {
        floodReports = reports;
        _unreadFloodReportCount = unread;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading flood reports: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showFloodReports() async {
    // Mark all as read by updating _lastViewedCreatedAtMs
    final List<Map<String, dynamic>> latestList =
        await FirebaseReportsService.getFloodReports();
    int latestTime = latestList.isNotEmpty
        ? (latestList.first['createdAtMs'] ?? 0)
        : 0;
    setState(() {
      _lastViewedCreatedAtMs = latestTime;
    });
    showDialog(
      context: context,
      builder: (context) {
        return const NotificationListDialog();
      },
    );
  }

  Color _getReportColor(String level) {
    switch (level.toLowerCase()) {
      case 'critical':
        return Colors.red[600]!;
      case 'high':
        return Colors.orange[600]!;
      case 'medium':
        return Colors.yellow[600]!;
      case 'low':
        return Colors.blue[600]!;
      case 'safe':
        return Colors.green[600]!;
      default:
        return Colors.grey[600]!;
    }
  }

  String _shortenLocationText(String location) {
    if (location.length <= 30) return location;
    return '${location.substring(0, 27)}...';
  }

  String _getDurationFromTimestamp(int timestampMs) {
    final now = DateTime.now();
    final reportTime = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    final difference = now.difference(reportTime);

    if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }

  // ignore: unused_element
  Widget _buildReportCard(Map<String, dynamic> report) {
    final reportType = report['type'] ?? 'unknown';
    final reportColor = _getReportColor(report['level']);
    final level = report['level'].toString().toUpperCase();

    // Get appropriate icon and title based on notification type
    IconData notificationIcon;
    String displayTitle;
    String unit = '';

    switch (reportType.toLowerCase()) {
      case 'waterlevel':
        notificationIcon = Icons.water_drop;
        displayTitle = report['location'] ?? 'Water Level Alert';
        unit = 'm';
        break;
      case 'rainprecipitation':
        notificationIcon = Icons.cloud;
        displayTitle = report['location'] ?? 'Rainfall Alert';
        unit = 'mm';
        break;
      case 'waterpressure':
        notificationIcon = Icons.speed;
        displayTitle = report['location'] ?? 'Water Pressure Alert';
        unit = 'kPa';
        break;
      case 'evacuation':
        notificationIcon = Icons.warning;
        displayTitle =
            report['title'] ?? report['location'] ?? 'Evacuation Alert';
        break;
      case 'emergency':
        notificationIcon = Icons.emergency;
        displayTitle =
            report['title'] ?? report['location'] ?? 'Emergency Alert';
        break;
      case 'maintenance':
        notificationIcon = Icons.build;
        displayTitle =
            report['title'] ?? report['location'] ?? 'Maintenance Alert';
        break;
      default:
        notificationIcon = Icons.notifications;
        displayTitle = report['title'] ?? report['location'] ?? 'Notification';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: reportColor.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // Status indicator
            Container(
              width: 4,
              height: 60,
              decoration: BoxDecoration(
                color: reportColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),

            // Report content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title/Location (first priority)
                  Text(
                    _shortenLocationText(displayTitle),
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[800],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),

                  // Show different content based on notification type
                  if ([
                    'waterlevel',
                    'rainprecipitation',
                    'waterpressure',
                  ].contains(reportType.toLowerCase())) ...[
                    // Sensor data specific display
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: reportColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${report['value']}$unit',
                            style: GoogleFonts.nunito(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: reportColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: reportColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            level,
                            style: GoogleFonts.nunito(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: reportColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    // Other notification types
                    if (report['message'] != null &&
                        report['message'].toString().isNotEmpty)
                      Text(
                        report['message'].toString(),
                        style: GoogleFonts.nunito(
                          fontSize: 12,
                          color: Colors.grey[600],
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    if (report['value'] != null && report['value'] > 0)
                      Container(
                        margin: const EdgeInsets.only(top: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: reportColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Value: ${report['value']}',
                          style: GoogleFonts.nunito(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: reportColor,
                          ),
                        ),
                      ),
                  ],
                  const SizedBox(height: 4),

                  // Duration
                  Row(
                    children: [
                      Icon(
                        Icons.access_time,
                        size: 12,
                        color: Colors.grey[500],
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _getDurationFromTimestamp(report['createdAtMs'] ?? 0),
                        style: GoogleFonts.nunito(
                          fontSize: 11,
                          color: Colors.grey[500],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Notification icon
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: reportColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(notificationIcon, color: reportColor, size: 20),
            ),
          ],
        ),
      ),
    );
  }

  void _show7DayForecast() {
    // Generate 7-day forecast data (simulated)
    final forecastData = List.generate(7, (index) {
      final date = DateTime.now().add(Duration(days: index));
      final baseTemp = 28.0;
      final tempVariation = (index % 3 - 1) * 2.0; // Vary temperature
      final conditions = [
        'Clear',
        'Clouds',
        'Rain',
        'Partly Cloudy',
        'Clear',
        'Rain',
        'Clouds',
      ];
      final icons = [
        Icons.wb_sunny,
        Icons.cloud,
        Icons.umbrella,
        Icons.cloud,
        Icons.wb_sunny,
        Icons.umbrella,
        Icons.cloud,
      ];

      return {
        'date': date,
        'day': _getDayName(date.weekday),
        'shortDay': _getShortDayName(date.weekday),
        'temperature': (baseTemp + tempVariation).round(),
        'condition': conditions[index % conditions.length],
        'icon': icons[index % icons.length],
        'humidity': 60 + (index * 5) % 30,
        'windSpeed': 5.0 + (index * 1.5) % 15.0, // Wind speed in m/s
        'rainfall': index % 3 == 0 ? (5 + index * 2) : 0,
      };
    });

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFFEAF4FB),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFEAF4FB), Color(0xFFFFFFFF)],
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.blueGrey.withValues(alpha: 0.15),
                blurRadius: 12,
                offset: const Offset(4, 4),
              ),
              BoxShadow(
                color: Colors.white.withValues(alpha: 0.8),
                blurRadius: 6,
                offset: const Offset(-3, -3),
                spreadRadius: -2,
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue[100],
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  Icons.calendar_today,
                  color: Colors.blue[600],
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '7-Day Weather Forecast',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: Colors.blue[900],
                      ),
                    ),
                    Text(
                      'Bogo City, Cebu, Philippines',
                      style: GoogleFonts.nunito(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        content: SizedBox(
          width: double.maxFinite,
          height: 180,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: forecastData
                  .map(
                    (day) => Container(
                      width: 100,
                      margin: const EdgeInsets.only(right: 8),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.blue[200]!.withValues(alpha: 0.2),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.blue.withValues(alpha: 0.08),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Day name
                            Text(
                              day['shortDay'] as String,
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                                color: Colors.blue[800],
                              ),
                              textAlign: TextAlign.center,
                            ),

                            // Weather icon
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.blue[50],
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                day['icon'] as IconData,
                                color: Colors.blue[600],
                                size: 20,
                              ),
                            ),

                            // Temperature
                            Text(
                              '${day['temperature']}°C',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: Colors.blue[700],
                              ),
                              textAlign: TextAlign.center,
                            ),

                            // Condition (compact)
                            Text(
                              day['condition'] as String,
                              style: GoogleFonts.nunito(
                                fontSize: 9,
                                color: Colors.grey[600],
                              ),
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),

                            // Humidity and Wind Speed (compact)
                            Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.water_drop,
                                      size: 10,
                                      color: Colors.blue[600],
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      '${day['humidity']}%',
                                      style: GoogleFonts.nunito(
                                        fontSize: 8,
                                        color: Colors.blue[600],
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.air,
                                      size: 10,
                                      color: Colors.grey[600],
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      '${(day['windSpeed'] as double).toStringAsFixed(1)}m/s',
                                      style: GoogleFonts.nunito(
                                        fontSize: 8,
                                        color: Colors.grey[600],
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.all(16),
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue[600],
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 4,
              ),
              child: Text(
                'Close',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getShortDayName(int weekday) {
    switch (weekday) {
      case 1:
        return 'Mon';
      case 2:
        return 'Tue';
      case 3:
        return 'Wed';
      case 4:
        return 'Thu';
      case 5:
        return 'Fri';
      case 6:
        return 'Sat';
      case 7:
        return 'Sun';
      default:
        return 'Unknown';
    }
  }

  String _getDayName(int weekday) {
    switch (weekday) {
      case 1:
        return 'Monday';
      case 2:
        return 'Tuesday';
      case 3:
        return 'Wednesday';
      case 4:
        return 'Thursday';
      case 5:
        return 'Friday';
      case 6:
        return 'Saturday';
      case 7:
        return 'Sunday';
      default:
        return 'Unknown';
    }
  }

  Future<void> fetchWeather() async {
    setState(() {
      isLoadingWeather = true;
      weatherError = null;
    });
    try {
      // Bogo City coordinates
      final lat = 11.0519;
      final lon = 124.0043;
      final apiKey = '7046252d1a0e5abf363e005e7c706aff';
      final url =
          'https://api.openweathermap.org/data/2.5/weather?lat=$lat&lon=$lon&appid=$apiKey&units=metric';
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          weather = {
            'temperature': data['main']['temp'].round(),
            'condition': data['weather'][0]['main'],
            'humidity': data['main']['humidity'],
            'wind_speed': data['wind'] != null
                ? (data['wind']['speed'] ?? 0)
                : 0,
            'icon': _mapWeatherToIcon(data['weather'][0]['main']),
          };
          isLoadingWeather = false;
        });
      } else {
        setState(() {
          weatherError = 'Failed to fetch weather.';
          isLoadingWeather = false;
        });
      }
    } catch (e) {
      setState(() {
        weatherError = 'Error: $e';
        isLoadingWeather = false;
      });
    }
  }

  IconData _mapWeatherToIcon(String condition) {
    switch (condition.toLowerCase()) {
      case 'clear':
        return Icons.wb_sunny;
      case 'clouds':
        return Icons.cloud;
      case 'rain':
        return Icons.umbrella;
      case 'thunderstorm':
        return Icons.flash_on;
      case 'drizzle':
        return Icons.grain;
      case 'snow':
        return Icons.ac_unit;
      default:
        return Icons.cloud;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE3F0FF),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with logo and notification bell
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        // Logo with border
                        GestureDetector(
                          onTap: () {
                            // Refresh the app
                            setState(() {
                              // Trigger a refresh by rebuilding the state
                            });
                            fetchWeather();
                          },
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF4FB),
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFFEAF4FB), Color(0xFFFFFFFF)],
                              ),
                              border: Border.all(
                                color: Colors.blue[200]!.withValues(alpha: 0.3),
                                width: 1.5,
                              ),
                              boxShadow: [
                                // Outer shadow (dark)
                                BoxShadow(
                                  color: Colors.blueGrey.withValues(
                                    alpha: 0.15,
                                  ),
                                  blurRadius: 12,
                                  offset: const Offset(4, 4),
                                ),
                                // Inner shadow (light)
                                BoxShadow(
                                  color: Colors.white.withValues(alpha: 0.8),
                                  blurRadius: 6,
                                  offset: const Offset(-3, -3),
                                  spreadRadius: -2,
                                ),
                              ],
                            ),
                            child: Image.asset(
                              'assets/logo.png',
                              width: 50,
                              height: 50,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF4FB),
                            borderRadius: BorderRadius.circular(20),
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFFEAF4FB), Color(0xFFFFFFFF)],
                            ),
                            border: Border.all(
                              color: Colors.blue[200]!.withValues(alpha: 0.3),
                              width: 1.5,
                            ),
                            boxShadow: [
                              // Outer shadow (dark)
                              BoxShadow(
                                color: Colors.blueGrey.withValues(alpha: 0.15),
                                blurRadius: 12,
                                offset: const Offset(4, 4),
                              ),
                              // Inner shadow (light)
                              BoxShadow(
                                color: Colors.white.withValues(alpha: 0.8),
                                blurRadius: 6,
                                offset: const Offset(-3, -3),
                                spreadRadius: -2,
                              ),
                            ],
                          ),
                          child: Text(
                            'BantayBaha',
                            style: GoogleFonts.montserratAlternates(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue[900],
                            ),
                          ),
                        ),
                      ],
                    ),
                    Stack(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF4FB),
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFFEAF4FB), Color(0xFFFFFFFF)],
                            ),
                            border: Border.all(
                              color: Colors.blue[200]!.withValues(alpha: 0.3),
                              width: 1.5,
                            ),
                            boxShadow: [
                              // Outer shadow (dark)
                              BoxShadow(
                                color: Colors.blueGrey.withValues(alpha: 0.15),
                                blurRadius: 12,
                                offset: const Offset(4, 4),
                              ),
                              // Inner shadow (light)
                              BoxShadow(
                                color: Colors.white.withValues(alpha: 0.8),
                                blurRadius: 6,
                                offset: const Offset(-3, -3),
                                spreadRadius: -2,
                              ),
                            ],
                          ),
                          child: IconButton(
                            onPressed: _showFloodReports,
                            icon: Icon(
                              Icons.notifications,
                              size: 28,
                              color: Colors.blue[700],
                            ),
                          ),
                        ),
                        if (_getFloodReportCount() > 0)
                          Positioned(
                            right: 8,
                            top: 8,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.red,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 16,
                                minHeight: 16,
                              ),
                              child: Text(
                                '${_getFloodReportCount()}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                // Location Permission Widget
                if (_showLocationPermission)
                  LocationPermissionWidget(
                    onLocationGranted: _onLocationGranted,
                  ),
                // Weather Forecast Section
                GestureDetector(
                  onTap: _show7DayForecast,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      vertical: 18,
                      horizontal: 20,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF4FB),
                      borderRadius: BorderRadius.circular(28),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFEAF4FB), Color(0xFFFFFFFF)],
                      ),
                      boxShadow: [
                        // Outer shadow
                        BoxShadow(
                          color: Colors.blueGrey.withValues(alpha: 0.10),
                          blurRadius: 24,
                          offset: const Offset(8, 8),
                        ),
                        // Inner shadow (simulated)
                        BoxShadow(
                          color: Colors.white.withValues(alpha: 0.8),
                          blurRadius: 8,
                          offset: const Offset(-6, -6),
                          spreadRadius: -4,
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on,
                              color: Color(0xFF1976D2),
                              size: 20,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Bogo City, Cebu, Philippines',
                              style: GoogleFonts.poppins(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: Colors.blue[900],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        isLoadingWeather
                            ? const Center(child: CircularProgressIndicator())
                            : weatherError != null
                            ? Text(
                                weatherError!,
                                style: const TextStyle(color: Colors.red),
                              )
                            : Row(
                                children: [
                                  Icon(
                                    weather!['icon'],
                                    size: 48,
                                    color: Colors.blue[700],
                                  ),
                                  const SizedBox(width: 18),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${weather!['temperature']}°C',
                                        style: GoogleFonts.poppins(
                                          fontSize: 32,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.blue[900],
                                        ),
                                      ),
                                      Text(
                                        weather!['condition'],
                                        style: GoogleFonts.nunito(
                                          fontSize: 18,
                                          color: Colors.blue[700],
                                        ),
                                      ),
                                      Text(
                                        'Humidity: ${weather!['humidity']}%  |  Wind: ${(weather!['wind_speed'] ?? 0).toStringAsFixed(1)} m/s',
                                        style: GoogleFonts.nunito(
                                          fontSize: 14,
                                          color: Colors.grey[700],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 28),

                // Sensor/Map Toggle Section (when location is enabled)
                if (_hasLocationPermission &&
                    _userLat != null &&
                    _userLng != null)
                  _buildSensorMapToggleSection(),

                const SizedBox(height: 28),
                Text(
                  'Evacuation Centers',
                  style: GoogleFonts.poppins(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.blue[900],
                  ),
                ),
                const SizedBox(height: 12),
                if (evacuationCenters.isEmpty)
                  Center(
                    child: Column(
                      children: [
                        const SizedBox(height: 8),
                        const CircularProgressIndicator(),
                        const SizedBox(height: 8),
                        Text(
                          'Loading evacuation centers...',
                          style: GoogleFonts.nunito(fontSize: 14),
                        ),
                      ],
                    ),
                  )
                else
                  ...evacuationCenters.map(
                    (c) => _buildEvacuationCenterCard(c),
                  ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) {
          setState(() {
            _selectedIndex = index;
          });
          if (index == 1) {
            // Emergency Hotline
            showModalBottomSheet(
              context: context,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              isScrollControlled: true,
              builder: (context) => const EmergencyHotlinesSheet(),
            );
          }
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(
            icon: Icon(Icons.phone_in_talk),
            label: 'Hotline',
          ),
        ],
        selectedItemColor: const Color(0xFF1976D2),
        unselectedItemColor: Colors.grey,
        backgroundColor: Colors.white,
        elevation: 12,
        type: BottomNavigationBarType.fixed,
      ),
    );
  }

  // Removed evacuation route direct launcher (not used)

  Widget _buildEvacuationCenterCard(Map<String, dynamic> center) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: Colors.blue[100],
            borderRadius: BorderRadius.circular(8),
          ),
          clipBehavior: Clip.antiAlias,
          child: Icon(Icons.location_on, color: Colors.blue[700]),
        ),
        title: Text(
          _shortenLocationText(center['name'] ?? 'Evacuation Center'),
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          _shortenLocationText(center['location']),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: _hasLocationPermission && _userLat != null && _userLng != null
            ? ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => EvacuationRouteMapPage(
                        start: LatLng(_userLat!, _userLng!),
                        destination: LatLng(
                          center['latitude'],
                          center['longitude'],
                        ),
                        destinationName: center['name'] ?? 'Evacuation Center',
                        destinationImageUrl: center['imageUrl']?.toString(),
                      ),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue[600],
                  foregroundColor: Colors.white,
                ),
                child: const Text('Route'),
              )
            : null,
      ),
    );
  }

  Widget _buildSensorMapToggleSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Toggle buttons
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey[300]!),
          ),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _showLiveMap = false;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 16,
                    ),
                    decoration: BoxDecoration(
                      color: !_showLiveMap
                          ? Colors.blue[600]
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.sensors,
                          size: 18,
                          color: !_showLiveMap
                              ? Colors.white
                              : Colors.grey[600],
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Nearest Sensor',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: !_showLiveMap
                                ? Colors.white
                                : Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _showLiveMap = true;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 16,
                    ),
                    decoration: BoxDecoration(
                      color: _showLiveMap
                          ? Colors.blue[600]
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.map,
                          size: 18,
                          color: _showLiveMap ? Colors.white : Colors.grey[600],
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Live Map',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: _showLiveMap
                                ? Colors.white
                                : Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Show either nearest sensor or live map based on toggle
        _showLiveMap
            ? LiveMapWidget(
                userLat: _userLat,
                userLng: _userLng,
                sensors: sensors,
                evacuationCenters: evacuationCenters,
              )
            : _buildNearestSensorSection(),
      ],
    );
  }

  Widget _buildNearestSensorSection() {
    // Find the nearest sensor to user's location
    Map<String, dynamic>? nearestSensor;
    double? nearestDistance;

    for (final sensor in sensors) {
      final distance = LocationService.calculateDistance(
        _userLat!,
        _userLng!,
        sensor['lat'],
        sensor['lng'],
      );

      if (nearestDistance == null || distance < nearestDistance) {
        nearestDistance = distance;
        nearestSensor = sensor;
      }
    }

    if (nearestSensor == null) return const SizedBox.shrink();

    final double nearestWaterLevel =
        (nearestSensor['waterLevel'] as num?)?.toDouble() ?? 0.0;
    final Color baseWaterColor = _getWaterLevelColor(nearestWaterLevel);
    final Color containerColor = baseWaterColor.withValues(alpha: .8);
    final Color primaryTextColor = _getContrastingTextColor(containerColor);
    final Color secondaryTextColor = primaryTextColor.withOpacity(
      primaryTextColor == Colors.white ? 0.78 : 0.72,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.my_location, color: Colors.blue[700], size: 20),
            const SizedBox(width: 8),
            Text(
              'Nearest Sensor',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.blue[900],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: containerColor,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nearestSensor['name'],
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: primaryTextColor,
                          ),
                        ),
                        Text(
                          '${(nearestDistance ?? 0).toStringAsFixed(1)} km away',
                          style: GoogleFonts.nunito(
                            fontSize: 14,
                            color: secondaryTextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Three readings with icons
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 16,
                  horizontal: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey[200]!),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildSensorInfo(
                        'Water Level',
                        '${nearestSensor['waterLevel']} cm',
                        Icons.water_drop,
                        Colors.blue[700]!,
                      ),
                    ),
                    Container(width: 1, height: 50, color: Colors.grey[300]),
                    Expanded(
                      child: _buildSensorInfo(
                        'Rain Precipitation',
                        '${nearestSensor['rainPrecipitation']} mm',
                        Icons.cloud_queue_outlined,
                        Colors.blue[700]!,
                      ),
                    ),
                    Container(width: 1, height: 50, color: Colors.grey[300]),
                    Expanded(
                      child: _buildSensorInfo(
                        'Water Pressure',
                        '${nearestSensor['waterPressure']} kPa',
                        Icons.speed,
                        Colors.blue[700]!,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) =>
                            SensorDetailsPage(sensor: nearestSensor!),
                      ),
                    );
                  },
                  icon: const Icon(Icons.info_outline),
                  label: const Text('View Details'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue[600],
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSensorInfo(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: GoogleFonts.nunito(
            fontSize: 11,
            color: Colors.grey[600],
            fontWeight: FontWeight.w500,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: color,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Color _getWaterLevelColor(double waterLevel) {
    final level = WaterLevelUtils.levelFor(
      waterLevel,
    ); // 'critical'|'high'|'medium'|'low'|'safe'
    switch (level) {
      case 'critical':
        return Colors.red[600]!;
      case 'high':
        return Colors.orange[600]!;
      case 'medium':
        return Colors.yellow[600]!;
      case 'low':
        return Colors.green[600]!;
      case 'safe':
      default:
        return Colors.blue[600]!;
    }
  }

  Color _getContrastingTextColor(Color background) {
    final double luminance = background.withAlpha(255).computeLuminance();
    return luminance > 0.55 ? Colors.black : Colors.white;
  }

  /// Monitor water level changes and trigger notifications
  void _monitorWaterLevel(String sensorId, String location, double waterLevel) {
    // Check if this is a new sensor or water level has changed significantly
    final lastLevel = _lastWaterLevels[sensorId];
    final hasNotificationBeenSent = _notificationSent[sensorId] ?? false;

    // Update the last known water level
    _lastWaterLevels[sensorId] = waterLevel;

    // Trigger notification if water level is MEDIUM or above
    if (WaterLevelUtils.shouldTriggerAlert(waterLevel)) {
      // Only send notification if:
      // 1. This is the first time we see this sensor with high water level, OR
      // 2. The water level has increased significantly (more than 5m increase)
      final shouldSendNotification =
          !hasNotificationBeenSent ||
          (lastLevel != null && waterLevel > lastLevel + 5.0);

      if (shouldSendNotification) {
        // Send flood alert notification
        FCMService.sendFloodAlert(
          waterLevel: waterLevel,
          location: location,
          sensorId: sensorId,
        );

        // Mark notification as sent for this sensor
        _notificationSent[sensorId] = true;
      }
    } else {
      // Reset notification flag when water level drops below threshold
      _notificationSent[sensorId] = false;
    }
  }

  /// Monitor rain precipitation and trigger notifications
  void _monitorRainPrecipitation(
    String sensorId,
    String location,
    double rainMm,
  ) {
    final lastRain = _lastRainValues[sensorId];
    final hasSent = _rainNotificationSent[sensorId] ?? false;

    _lastRainValues[sensorId] = rainMm;

    if (RainUtils.shouldTriggerAlert(rainMm)) {
      final shouldSend =
          !hasSent || (lastRain != null && rainMm > lastRain + 10.0);
      if (shouldSend) {
        FCMService.sendRainAlert(
          rainMm: rainMm,
          location: location,
          sensorId: sensorId,
        );
        _rainNotificationSent[sensorId] = true;
      }
    } else {
      _rainNotificationSent[sensorId] = false;
    }
  }

  /// Monitor water pressure and trigger notifications
  void _monitorWaterPressure(
    String sensorId,
    String location,
    double pressureKpa,
  ) {
    final hasSent = _pressureNotificationSent[sensorId] ?? false;

    _lastPressureValues[sensorId] = pressureKpa;

    // Only send ONE notification for a contiguous period where pressure
    // stays above the alert threshold. It will reset once it drops below.
    if (WaterPressureUtils.shouldTriggerAlert(pressureKpa)) {
      if (!hasSent) {
        FCMService.sendWaterPressureAlert(
          pressureKpa: pressureKpa,
          location: location,
          sensorId: sensorId,
        );
        _pressureNotificationSent[sensorId] = true;
      }
    } else {
      // Reset when pressure goes back below threshold so future spikes can alert
      _pressureNotificationSent[sensorId] = false;
    }
  }
}

/// Shows historical flood alerts & notifications from Firestore
class NotificationListDialog extends StatelessWidget {
  const NotificationListDialog({super.key});
  @override
  Widget build(BuildContext context) {
    Color colorForWaterLevelTag(String level) {
      switch (level) {
        case 'critical':
          return Colors.red[600]!;
        case 'high':
          return Colors.orange[600]!;
        case 'medium':
          return Colors.yellow[700]!;
        case 'low':
          return Colors.green[600]!;
        case 'safe':
          return Colors.blue[600]!;
        default:
          return Colors.blueGrey[400]!;
      }
    }

    Color colorForRainLevelTag(String level) {
      switch (level) {
        case 'red':
          return Colors.red[600]!;
        case 'orange':
          return Colors.orange[600]!;
        case 'yellow':
          return Colors.yellow[700]!;
        default:
          return Colors.blueGrey[400]!;
      }
    }

    Color colorForPressureLevelTag(String level) {
      switch (level) {
        case 'critical':
          return Colors.red[700]!;
        case 'high':
          return Colors.orange[600]!;
        case 'medium':
          return Colors.yellow[700]!;
        case 'low':
        default:
          return Colors.green[600]!;
      }
    }

    return Dialog(
      backgroundColor: const Color(0xFFE3F0FF), // Sky blue
      insetPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 380, maxHeight: 600),
        padding: const EdgeInsets.only(top: 6, bottom: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Notifications',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, size: 22, color: Colors.grey[650]),
                    onPressed: () => Navigator.of(context).pop(),
                    splashRadius: 20,
                  ),
                ],
              ),
            ),
            Expanded(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: FirebaseReportsService.getFloodReportsStream(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final notifications = snapshot.data ?? [];
                  if (notifications.isEmpty) {
                    return Center(
                      child: Text(
                        'No alerts.',
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    itemCount: notifications.length,
                    itemBuilder: (context, index) {
                      final n = notifications[index];
                      final int createdAtMs =
                          (n['createdAtMs'] as num?)?.toInt() ?? 0;
                      final String levelLower = (n['level'] ?? '')
                          .toString()
                          .toLowerCase();
                      final String typeLower = (n['type'] ?? '')
                          .toString()
                          .toLowerCase();
                      final double value =
                          (n['value'] as num?)?.toDouble() ?? 0.0;
                      final String location =
                          (n['location'] ?? 'Unknown Location').toString();
                      String computedLevel;
                      Color color;
                      IconData alertIcon;
                      String valueText;

                      if (typeLower == 'waterlevel') {
                        computedLevel = levelLower.isNotEmpty
                            ? levelLower
                            : WaterLevelUtils.levelFor(value);
                        color = colorForWaterLevelTag(computedLevel);
                        alertIcon = Icons.water_drop;
                        valueText = '${value.toStringAsFixed(1)} m';
                      } else if (typeLower == 'rain' ||
                          typeLower == 'rainprecipitation') {
                        computedLevel = levelLower.isNotEmpty
                            ? levelLower
                            : RainUtils.levelFor(value);
                        color = colorForRainLevelTag(computedLevel);
                        alertIcon = Icons.cloud;
                        valueText = '${value.toStringAsFixed(1)} mm';
                      } else if (typeLower == 'waterpressure') {
                        computedLevel = levelLower.isNotEmpty
                            ? levelLower
                            : WaterPressureUtils.levelFor(value);
                        color = colorForPressureLevelTag(computedLevel);
                        alertIcon = Icons.speed;
                        valueText = '${value.toStringAsFixed(1)} kPa';
                      } else {
                        computedLevel = levelLower.isNotEmpty
                            ? levelLower
                            : 'info';
                        color = Colors.blueGrey[400]!;
                        alertIcon = Icons.notifications;
                        valueText = value.toStringAsFixed(1);
                      }

                      final String levelText = computedLevel.toUpperCase();

                      // Format sensor type for display
                      String sensorTypeText = '';
                      if (typeLower == 'waterlevel') {
                        sensorTypeText = 'Water Level';
                      } else if (typeLower == 'rain' ||
                          typeLower == 'rainprecipitation') {
                        sensorTypeText = 'Rain Precipitation';
                      } else if (typeLower == 'waterpressure') {
                        sensorTypeText = 'Water Pressure';
                      } else {
                        sensorTypeText = typeLower
                            .replaceAll(RegExp(r'[_-]'), ' ')
                            .split(' ')
                            .map(
                              (word) => word.isEmpty
                                  ? ''
                                  : word[0].toUpperCase() + word.substring(1),
                            )
                            .join(' ');
                      }

                      // Format relative time
                      String getRelativeTime(int timestampMs) {
                        final now = DateTime.now();
                        final reportTime = DateTime.fromMillisecondsSinceEpoch(
                          timestampMs,
                        );
                        final difference = now.difference(reportTime);

                        if (difference.inDays > 0) {
                          return '${difference.inDays}${difference.inDays == 1 ? ' day' : ' days'} ago';
                        } else if (difference.inHours > 0) {
                          return '${difference.inHours}${difference.inHours == 1 ? ' hour' : 'hrs'} ago';
                        } else if (difference.inMinutes > 0) {
                          return '${difference.inMinutes}${difference.inMinutes == 1 ? ' minute' : 'mins'} ago';
                        } else {
                          return 'Just now';
                        }
                      }

                      final String relativeTime = getRelativeTime(createdAtMs);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey[200]!),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Icon with subtle background
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(alertIcon, color: color, size: 20),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Location name
                                    Text(
                                      location,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.poppins(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.grey[900],
                                        height: 1.3,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    // Sensor type
                                    if (sensorTypeText.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 4,
                                        ),
                                        child: Text(
                                          sensorTypeText,
                                          style: GoogleFonts.nunito(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                      ),
                                    const SizedBox(height: 6),
                                    // Level and value in a clean row
                                    Wrap(
                                      spacing: 12,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          levelText,
                                          style: GoogleFonts.nunito(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: color,
                                          ),
                                        ),
                                        Text(
                                          '•',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[400],
                                          ),
                                        ),
                                        Text(
                                          valueText,
                                          style: GoogleFonts.nunito(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                            color: Colors.grey[700],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    // Timestamp
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.access_time,
                                          size: 13,
                                          color: Colors.grey[500],
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          relativeTime,
                                          style: GoogleFonts.nunito(
                                            fontSize: 12,
                                            color: Colors.grey[500],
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
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
