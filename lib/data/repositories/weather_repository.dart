import '../datasources/weather_datasource.dart';
import '../models/weather_model.dart';

/// Repository for weather-related operations.
class WeatherRepository {
  /// Fetch current weather.
  Future<WeatherModel> fetchWeather() async {
    return WeatherDataSource.fetchWeather();
  }
}

