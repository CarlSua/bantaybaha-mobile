import 'package:flutter/material.dart';

/// Data model representing weather information.
class WeatherModel {
  final int temperature;
  final String condition;
  final int humidity;
  final double windSpeed;
  final IconData icon;

  const WeatherModel({
    required this.temperature,
    required this.condition,
    required this.humidity,
    required this.windSpeed,
    required this.icon,
  });

  /// Create from OpenWeatherMap API response.
  factory WeatherModel.fromJson(Map<String, dynamic> json) {
    final condition = json['weather'][0]['main'] as String;
    return WeatherModel(
      temperature: (json['main']['temp'] as num).round(),
      condition: condition,
      humidity: json['main']['humidity'] as int,
      windSpeed: json['wind'] != null
          ? (json['wind']['speed'] ?? 0).toDouble()
          : 0.0,
      icon: _mapWeatherToIcon(condition),
    );
  }

  /// Convert to map for UI consumption.
  Map<String, dynamic> toMap() {
    return {
      'temperature': temperature,
      'condition': condition,
      'humidity': humidity,
      'wind_speed': windSpeed,
      'icon': icon,
    };
  }

  static IconData _mapWeatherToIcon(String condition) {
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
}

