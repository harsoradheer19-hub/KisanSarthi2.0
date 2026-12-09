class CurrentWeather {
  final bool available;
  final bool configurationRequired;
  final String location;
  final double? temperatureC;
  final String condition;
  final int? humidityPercent;
  final double? rainfallMm;
  final String message;
  final String farmingInsight;

  const CurrentWeather({
    required this.available,
    this.configurationRequired = false,
    required this.location,
    this.temperatureC,
    this.condition = '',
    this.humidityPercent,
    this.rainfallMm,
    this.message = '',
    this.farmingInsight = '',
  });

  factory CurrentWeather.fromJson(Map<String, dynamic> json) {
    return CurrentWeather(
      available: json['available'] == true,
      configurationRequired: json['configuration_required'] == true,
      location: (json['location'] ?? 'India').toString(),
      temperatureC: (json['temperature_c'] as num?)?.toDouble(),
      condition: (json['condition'] ?? '').toString(),
      humidityPercent: (json['humidity_percent'] as num?)?.toInt(),
      rainfallMm: (json['rainfall_mm'] as num?)?.toDouble(),
      message: (json['message'] ?? '').toString(),
      farmingInsight: (json['farming_insight'] ?? '').toString(),
    );
  }
}

class WeatherTrendPoint {
  final String label;
  final double temperatureC;
  final double humidityPercent;
  final double rainfallMm;

  const WeatherTrendPoint({
    required this.label,
    required this.temperatureC,
    required this.humidityPercent,
    required this.rainfallMm,
  });

  factory WeatherTrendPoint.fromJson(Map<String, dynamic> json) {
    return WeatherTrendPoint(
      label: (json['label'] ?? '').toString(),
      temperatureC: (json['temperature_c'] as num?)?.toDouble() ?? 0,
      humidityPercent: (json['humidity_percent'] as num?)?.toDouble() ?? 0,
      rainfallMm: (json['rainfall_mm'] as num?)?.toDouble() ?? 0,
    );
  }
}
