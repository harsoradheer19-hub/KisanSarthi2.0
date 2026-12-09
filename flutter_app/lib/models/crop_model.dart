import 'weather_model.dart';

class CropModel {
  final String id;
  final String cropName;
  final String location;
  final String state;
  final String district;
  final DateTime sowingDate;
  final DateTime expectedHarvestDate;
  final int expectedDurationDays;
  final int cropAgeDays;
  final int estimatedProgressPercent;
  final String estimatedGrowthStage;
  final String status;
  final String notes;
  final bool isEstimated;

  const CropModel({
    required this.id,
    required this.cropName,
    required this.location,
    this.state = '',
    this.district = '',
    required this.sowingDate,
    required this.expectedHarvestDate,
    required this.expectedDurationDays,
    required this.cropAgeDays,
    required this.estimatedProgressPercent,
    required this.estimatedGrowthStage,
    required this.status,
    this.notes = '',
    this.isEstimated = true,
  });

  factory CropModel.fromJson(Map<String, dynamic> json) {
    return CropModel(
      id: (json['id'] ?? '').toString(),
      cropName: (json['crop_name'] ?? '').toString(),
      location: (json['location'] ?? '').toString(),
      state: (json['state'] ?? '').toString(),
      district: (json['district'] ?? '').toString(),
      sowingDate: DateTime.parse(json['sowing_date'].toString()),
      expectedHarvestDate: DateTime.parse(json['expected_harvest_date'].toString()),
      expectedDurationDays: (json['expected_duration_days'] as num?)?.toInt() ?? 120,
      cropAgeDays: (json['crop_age_days'] as num?)?.toInt() ?? 0,
      estimatedProgressPercent: (json['estimated_progress_percent'] as num?)?.toInt() ?? 0,
      estimatedGrowthStage: (json['estimated_growth_stage'] ?? 'Vegetative').toString(),
      status: (json['status'] ?? 'Growing').toString(),
      notes: (json['notes'] ?? '').toString(),
      isEstimated: json['is_estimated'] != false,
    );
  }
}

class TemperatureSuitability {
  final double? currentTempC;
  final double suitableMinC;
  final double suitableMaxC;
  final String status;
  final String note;

  const TemperatureSuitability({
    this.currentTempC,
    required this.suitableMinC,
    required this.suitableMaxC,
    required this.status,
    required this.note,
  });

  factory TemperatureSuitability.fromJson(Map<String, dynamic> json) {
    return TemperatureSuitability(
      currentTempC: (json['current_temp_c'] as num?)?.toDouble(),
      suitableMinC: (json['suitable_min_c'] as num?)?.toDouble() ?? 18,
      suitableMaxC: (json['suitable_max_c'] as num?)?.toDouble() ?? 32,
      status: (json['status'] ?? 'Unavailable').toString(),
      note: (json['note'] ?? '').toString(),
    );
  }
}

class EnsoOutlook {
  final String status;
  final String summary;
  final String source;
  final String updated;
  final double? oniValue;
  final bool isLive;

  const EnsoOutlook({
    required this.status,
    required this.summary,
    required this.source,
    required this.updated,
    this.oniValue,
    this.isLive = false,
  });

  factory EnsoOutlook.fromJson(Map<String, dynamic> json) {
    return EnsoOutlook(
      status: (json['status'] ?? 'Unavailable').toString(),
      summary: (json['summary'] ?? '').toString(),
      source: (json['source'] ?? 'NOAA CPC').toString(),
      updated: (json['updated'] ?? '').toString(),
      oniValue: (json['oni_value'] as num?)?.toDouble(),
      isLive: json['is_live'] == true,
    );
  }
}

class CropAnalytics {
  final CropModel crop;
  final String progressDisclaimer;
  final int weatherTimeframeDays;
  final bool weatherAvailable;
  final String weatherStatusMessage;
  final double? currentTempC;
  final double? currentHumidityPercent;
  final double? currentRainfallMm;
  final String weatherLocation;
  final List<WeatherTrendPoint> weatherTrend;
  final String weatherDataNote;
  final TemperatureSuitability temperatureSuitability;
  final EnsoOutlook ensoOutlook;
  final Map<String, dynamic>? climateReference;
  final List<Map<String, dynamic>> recentAdvisories;

  const CropAnalytics({
    required this.crop,
    required this.progressDisclaimer,
    required this.weatherTimeframeDays,
    required this.weatherAvailable,
    required this.weatherStatusMessage,
    this.currentTempC,
    this.currentHumidityPercent,
    this.currentRainfallMm,
    required this.weatherLocation,
    required this.weatherTrend,
    required this.weatherDataNote,
    required this.temperatureSuitability,
    required this.ensoOutlook,
    this.climateReference,
    required this.recentAdvisories,
  });

  factory CropAnalytics.fromJson(Map<String, dynamic> json) {
    return CropAnalytics(
      crop: CropModel.fromJson(json['crop'] as Map<String, dynamic>),
      progressDisclaimer: (json['progress_disclaimer'] ?? '').toString(),
      weatherTimeframeDays: (json['weather_timeframe_days'] as num?)?.toInt() ?? 7,
      weatherAvailable: json['weather_available'] == true,
      weatherStatusMessage: (json['weather_status_message'] ?? '').toString(),
      currentTempC: (json['current_temp_c'] as num?)?.toDouble(),
      currentHumidityPercent: (json['current_humidity_percent'] as num?)?.toDouble(),
      currentRainfallMm: (json['current_rainfall_mm'] as num?)?.toDouble(),
      weatherLocation: (json['weather_location'] ?? '').toString(),
      weatherTrend: ((json['weather_trend'] as List?) ?? [])
          .map((e) => WeatherTrendPoint.fromJson(e as Map<String, dynamic>))
          .toList(),
      weatherDataNote: (json['weather_data_note'] ?? '').toString(),
      temperatureSuitability: TemperatureSuitability.fromJson(
          json['temperature_suitability'] as Map<String, dynamic>),
      ensoOutlook: EnsoOutlook.fromJson(json['enso_outlook'] as Map<String, dynamic>),
      climateReference: json['climate_reference'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(json['climate_reference'] as Map)
          : null,
      recentAdvisories: ((json['recent_advisories'] as List?) ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList(),
    );
  }
}
