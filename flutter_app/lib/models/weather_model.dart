class CurrentWeather {
  final bool available;
  final bool configurationRequired;
  final String location;
  final double? temperatureC;
  final String condition;
  final int? humidityPercent;
  final double? rainfallMm;
  final double? windSpeedMs;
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
    this.windSpeedMs,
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
      windSpeedMs: (json['wind_speed_ms'] as num?)?.toDouble(),
      message: (json['message'] ?? '').toString(),
      farmingInsight: (json['farming_insight'] ?? '').toString(),
    );
  }
}

class WeatherOutlookData {
  final CurrentWeather current;
  final List<WeatherTrendPoint> forecast;
  final String forecastNote;
  final Map<String, dynamic> enso;
  final Map<String, dynamic> climateSummary;

  const WeatherOutlookData({
    required this.current,
    required this.forecast,
    required this.forecastNote,
    required this.enso,
    required this.climateSummary,
  });

  factory WeatherOutlookData.fromJson(Map<String, dynamic> json) {
    final rawForecast = (json['forecast'] as List?) ?? [];
    return WeatherOutlookData(
      current: CurrentWeather.fromJson(
        Map<String, dynamic>.from((json['current'] as Map?) ?? {}),
      ),
      forecast: rawForecast
          .map((e) => WeatherTrendPoint.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      forecastNote: (json['forecast_note'] ?? '').toString(),
      enso: Map<String, dynamic>.from((json['enso'] as Map?) ?? {}),
      climateSummary: Map<String, dynamic>.from((json['climate_summary'] as Map?) ?? {}),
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
