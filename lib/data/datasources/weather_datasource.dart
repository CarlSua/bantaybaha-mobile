import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../core/constants/app_constants.dart';
import '../models/weather_model.dart';

/// Data source for weather API operations.
class WeatherDataSource {
  /// Fetch current weather for Bogo City.
  static Future<WeatherModel> fetchWeather() async {
    final lat = AppConstants.defaultLatitude;
    final lon = AppConstants.defaultLongitude;
    final apiKey = AppConstants.weatherApiKey;
    final url =
        'https://api.openweathermap.org/data/2.5/weather?lat=$lat&lon=$lon&appid=$apiKey&units=metric';

    final response = await http.get(Uri.parse(url));

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return WeatherModel.fromJson(data);
    } else {
      throw Exception('Failed to fetch weather: ${response.statusCode}');
    }
  }
}

