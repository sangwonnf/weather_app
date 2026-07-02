import 'dart:convert';
import 'package:flutter/services.dart';
import '../../../../core/errors/exceptions.dart';
import '../models/weather_model.dart';
import '../models/weather_forecast_model.dart';

abstract class WeatherLocalDataSource {
  Future<WeatherModel> getCurrentWeather(String location);
  Future<List<WeatherForecastModel>> getWeatherForecast(String location);
  Future<WeatherModel> getCurrentWeatherByCoordinates(double lat, double lon);
  Future<List<WeatherForecastModel>> getWeatherForecastByCoordinates(double lat, double lon);
}

class WeatherLocalDataSourceImpl implements WeatherLocalDataSource {
  final Map<String, dynamic> _weatherData = {};
  bool _isDataLoaded = false;

  Future<void> _loadWeatherData() async {
    if (!_isDataLoaded) {
      try {
        final String jsonString = await rootBundle.loadString('assets/data/weather_data.json');
        _weatherData.addAll(json.decode(jsonString) as Map<String, dynamic>);
        _isDataLoaded = true;
      } catch (e) {
        throw CacheException(message: 'Failed to load weather data: $e');
      }
    }
  }

  @override
  Future<WeatherModel> getCurrentWeather(String location) async {
    await _loadWeatherData();

    try {
      //   () 
      if (location.toLowerCase() == '' || location.toLowerCase() == 'seoul') {
        final weatherJson = _weatherData['current_weather'] as Map<String, dynamic>;
        return WeatherModel.fromJson(weatherJson);
      }

      //   
      final locations = _weatherData['locations'] as List<dynamic>;
      for (final locationData in locations) {
        final weatherJson = locationData['current_weather'] as Map<String, dynamic>;
        final locationName = weatherJson['location'] as String;
        
        if (locationName.toLowerCase() == location.toLowerCase()) {
          return WeatherModel.fromJson(weatherJson);
        }
      }

      //      
      final weatherJson = _weatherData['current_weather'] as Map<String, dynamic>;
      return WeatherModel.fromJson(weatherJson);
    } catch (e) {
      throw CacheException(message: 'Failed to get current weather: $e');
    }
  }

  @override
  Future<List<WeatherForecastModel>> getWeatherForecast(String location) async {
    await _loadWeatherData();

    try {
      final forecastList = _weatherData['forecast'] as List<dynamic>;
      return forecastList
          .map((json) => WeatherForecastModel.fromJson(json as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw CacheException(message: 'Failed to get weather forecast: $e');
    }
  }

  @override
  Future<WeatherModel> getCurrentWeatherByCoordinates(double lat, double lon) async {
    //      
    //         
    return getCurrentWeather('');
  }

  @override
  Future<List<WeatherForecastModel>> getWeatherForecastByCoordinates(double lat, double lon) async {
    //      
    return getWeatherForecast('');
  }
}