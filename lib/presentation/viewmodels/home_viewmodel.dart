import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../core/services/fcm_service.dart';
import '../../core/utils/rain_utils.dart';
import '../../core/utils/water_level_utils.dart';
import '../../core/utils/water_pressure_utils.dart';
import '../../data/models/evacuation_center_model.dart';
import '../../data/models/flood_report_model.dart';
import '../../data/models/sensor_model.dart';
import '../../data/models/weather_model.dart';
import '../../data/repositories/evacuation_center_repository.dart';
import '../../data/repositories/flood_report_repository.dart';
import '../../data/repositories/sensor_repository.dart';
import '../../data/repositories/weather_repository.dart';

/// ViewModel for the home screen, managing state and business logic.
class HomeViewModel extends ChangeNotifier {
  final SensorRepository _sensorRepository = SensorRepository();
  final EvacuationCenterRepository _evacuationCenterRepository =
      EvacuationCenterRepository();
  final FloodReportRepository _floodReportRepository =
      FloodReportRepository();
  final WeatherRepository _weatherRepository = WeatherRepository();

  // State
  List<SensorModel> _sensors = [];
  List<EvacuationCenterModel> _evacuationCenters = [];
  List<FloodReportModel> _floodReports = [];
  WeatherModel? _weather;
  bool _isLoadingWeather = true;
  String? _weatherError;
  bool _hasLocationPermission = false;
  double? _userLat;
  double? _userLng;
  bool _showLocationPermission = true;
  bool _showLiveMap = false;
  int _lastViewedCreatedAtMs = 0;

  // Water level monitoring for notifications
  final Map<String, double> _lastWaterLevels = {};
  final Map<String, bool> _notificationSent = {};
  final Map<String, double> _lastRainValues = {};
  final Map<String, bool> _rainNotificationSent = {};
  final Map<String, double> _lastPressureValues = {};
  final Map<String, bool> _pressureNotificationSent = {};

  // Subscriptions
  StreamSubscription<List<SensorModel>>? _sensorsSub;
  StreamSubscription<List<EvacuationCenterModel>>? _evacSub;
  StreamSubscription<List<FloodReportModel>>? _reportsSub;

  // Getters
  List<SensorModel> get sensors => _sensors;
  List<EvacuationCenterModel> get evacuationCenters => _evacuationCenters;
  List<FloodReportModel> get floodReports => _floodReports;
  WeatherModel? get weather => _weather;
  bool get isLoadingWeather => _isLoadingWeather;
  String? get weatherError => _weatherError;
  bool get hasLocationPermission => _hasLocationPermission;
  double? get userLat => _userLat;
  double? get userLng => _userLng;
  bool get showLocationPermission => _showLocationPermission;
  bool get showLiveMap => _showLiveMap;
  int get unreadFloodReportCount => _getFloodReportCount();

  /// Initialize the view model.
  void initialize() {
    _initRealtimeDatabaseListeners();
    _listenToFloodReports();
    fetchWeather();
  }

  /// Initialize Realtime Database listeners.
  void _initRealtimeDatabaseListeners() {
    _sensorsSub?.cancel();
    _sensorsSub = _sensorRepository.getSensorsStream().listen(
      (sensors) {
        _sensors = sensors;
        // Monitor water levels, rain, and pressure for notifications
        for (final sensor in sensors) {
          _monitorWaterLevel(sensor);
          _monitorRainPrecipitation(sensor);
          _monitorWaterPressure(sensor);
        }
        notifyListeners();
      },
    );

    _evacSub?.cancel();
    _evacSub = _evacuationCenterRepository
        .getEvacuationCentersStream()
        .listen((centers) {
      _evacuationCenters = centers;
      notifyListeners();
    });
  }

  /// Listen to flood reports stream.
  void _listenToFloodReports() {
    _reportsSub?.cancel();
    _reportsSub = _floodReportRepository.getFloodReportsStream().listen((
      reports,
    ) {
      _floodReports = reports;
      notifyListeners();
    }, onError: (_) {});
  }

  /// Set location data (called from widget after permission check).
  void setLocationData(double? lat, double? lng) {
    _userLat = lat;
    _userLng = lng;
    notifyListeners();
  }

  /// Set location permission status.
  void setLocationPermission(bool hasPermission, double? lat, double? lng) {
    _hasLocationPermission = hasPermission;
    _userLat = lat;
    _userLng = lng;
    _showLocationPermission = !hasPermission;
    notifyListeners();
  }

  /// Toggle between sensor list and live map.
  void toggleView(bool showMap) {
    _showLiveMap = showMap;
    notifyListeners();
  }

  /// Fetch weather data.
  Future<void> fetchWeather() async {
    _isLoadingWeather = true;
    _weatherError = null;
    notifyListeners();

    try {
      _weather = await _weatherRepository.fetchWeather();
      _weatherError = null;
    } catch (e) {
      _weatherError = 'Error: $e';
    } finally {
      _isLoadingWeather = false;
      notifyListeners();
    }
  }

  /// Get flood report count.
  int _getFloodReportCount() {
    return _floodReports
        .where((r) => r.createdAtMs > _lastViewedCreatedAtMs)
        .length;
  }

  /// Mark flood reports as viewed.
  void markFloodReportsAsViewed() async {
    final latestList = await _floodReportRepository.getFloodReports();
    int latestTime = latestList.isNotEmpty
        ? (latestList.first.createdAtMs)
        : 0;
    _lastViewedCreatedAtMs = latestTime;
    notifyListeners();
  }

  /// Find nearest sensor to user location.
  SensorModel? findNearestSensor() {
    if (!_hasLocationPermission || _userLat == null || _userLng == null) {
      return null;
    }
    return _sensorRepository.findNearestSensor(
      _sensors,
      _userLat!,
      _userLng!,
    );
  }

  /// Monitor water level changes and trigger notifications.
  void _monitorWaterLevel(SensorModel sensor) {
    final sensorId = sensor.id;
    final lastLevel = _lastWaterLevels[sensorId];
    final hasNotificationBeenSent = _notificationSent[sensorId] ?? false;

    _lastWaterLevels[sensorId] = sensor.waterLevel;

    if (WaterLevelUtils.shouldTriggerAlert(sensor.waterLevel)) {
      final shouldSendNotification =
          !hasNotificationBeenSent ||
          (lastLevel != null && sensor.waterLevel > lastLevel + 5.0);

      if (shouldSendNotification) {
        FCMService.sendFloodAlert(
          waterLevel: sensor.waterLevel,
          location: sensor.name,
          sensorId: sensorId,
        );
        _notificationSent[sensorId] = true;
      }
    } else {
      _notificationSent[sensorId] = false;
    }
  }

  /// Monitor rain precipitation and trigger notifications.
  void _monitorRainPrecipitation(SensorModel sensor) {
    final sensorId = sensor.id;
    final lastRain = _lastRainValues[sensorId];
    final hasSent = _rainNotificationSent[sensorId] ?? false;

    _lastRainValues[sensorId] = sensor.rainPrecipitation;

    if (RainUtils.shouldTriggerAlert(sensor.rainPrecipitation)) {
      final shouldSend =
          !hasSent ||
          (lastRain != null &&
              sensor.rainPrecipitation > lastRain + 10.0);
      if (shouldSend) {
        FCMService.sendRainAlert(
          rainMm: sensor.rainPrecipitation,
          location: sensor.name,
          sensorId: sensorId,
        );
        _rainNotificationSent[sensorId] = true;
      }
    } else {
      _rainNotificationSent[sensorId] = false;
    }
  }

  /// Monitor water pressure and trigger notifications.
  void _monitorWaterPressure(SensorModel sensor) {
    final sensorId = sensor.id;
    final lastPressure = _lastPressureValues[sensorId];
    final hasSent = _pressureNotificationSent[sensorId] ?? false;

    _lastPressureValues[sensorId] = sensor.waterPressure;

    if (WaterPressureUtils.shouldTriggerAlert(sensor.waterPressure)) {
      final shouldSend =
          !hasSent ||
          (lastPressure != null && sensor.waterPressure > lastPressure + 20.0);
      if (shouldSend) {
        FCMService.sendWaterPressureAlert(
          pressureKpa: sensor.waterPressure,
          location: sensor.name,
          sensorId: sensorId,
        );
        _pressureNotificationSent[sensorId] = true;
      }
    } else {
      _pressureNotificationSent[sensorId] = false;
    }
  }

  @override
  void dispose() {
    _sensorsSub?.cancel();
    _evacSub?.cancel();
    _reportsSub?.cancel();
    super.dispose();
  }
}

