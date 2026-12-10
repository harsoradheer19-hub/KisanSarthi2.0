import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../models/weather_model.dart';
import '../../providers/app_state.dart';
import '../your_crop/weather_chart.dart';

/// Interactive slide-up sheet showing brief weather telemetry, 5-day forecast, and El Niño / ENSO threats.
class WeatherOutlookSheet extends StatefulWidget {
  final AppState appState;
  final String location;
  final String stateName;
  final WeatherOutlookData? preloaded;

  const WeatherOutlookSheet({
    super.key,
    required this.appState,
    required this.location,
    required this.stateName,
    this.preloaded,
  });

  static Future<void> show(
    BuildContext context, {
    required AppState appState,
    required String location,
    required String stateName,
    WeatherOutlookData? preloaded,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => WeatherOutlookSheet(
        appState: appState,
        location: location,
        stateName: stateName,
        preloaded: preloaded,
      ),
    );
  }

  @override
  State<WeatherOutlookSheet> createState() => _WeatherOutlookSheetState();
}

class _WeatherOutlookSheetState extends State<WeatherOutlookSheet> {
  WeatherOutlookData? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.preloaded != null) {
      _data = widget.preloaded;
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await widget.appState.api.getWeatherOutlook(
        location: widget.location,
        state: widget.stateName,
      );
      if (mounted) setState(() => _data = res);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fallbackWeather = widget.appState.weather;
    final current = _data?.current ?? fallbackWeather;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.82,
      maxChildSize: 0.94,
      minChildSize: 0.50,
      builder: (_, scrollCtrl) => SingleChildScrollView(
        controller: scrollCtrl,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(Icons.wb_sunny_rounded, color: AppColors.sunYellow, size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Weather & Climate Outlook',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryText,
                        ),
                      ),
                      Text(
                        current?.location ?? widget.location,
                        style: const TextStyle(fontSize: 12.5, color: AppColors.secondaryText),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_rounded, color: AppColors.primaryGreen),
                  tooltip: 'Refresh weather',
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Brief Current Weather Telemetry Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.secondaryBackground,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        current?.temperatureC != null ? '${current!.temperatureC!.round()}°C' : '--°C',
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryText,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              current?.condition.isNotEmpty == true
                                  ? current!.condition
                                  : 'Live Weather',
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryText,
                              ),
                            ),
                            if (current?.farmingInsight.isNotEmpty == true) ...[
                              const SizedBox(height: 2),
                              Text(
                                current!.farmingInsight,
                                style: const TextStyle(fontSize: 12, color: AppColors.secondaryText),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _MetricChip(
                          icon: Icons.water_drop_rounded,
                          label: 'Humidity',
                          value: current?.humidityPercent != null ? '${current!.humidityPercent}%' : '--%',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MetricChip(
                          icon: Icons.grain_rounded,
                          label: 'Rainfall',
                          value: current?.rainfallMm != null
                              ? '${current!.rainfallMm!.toStringAsFixed(1)} mm'
                              : '-- mm',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MetricChip(
                          icon: Icons.air_rounded,
                          label: 'Wind',
                          value: current?.windSpeedMs != null
                              ? '${current!.windSpeedMs!.toStringAsFixed(1)} m/s'
                              : '-- m/s',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primaryGreen),
                ),
              )
            else if (_error != null)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.subtleCream,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.warningOrange.withValues(alpha: 0.4)),
                ),
                child: Text(
                  'Could not load forecast details: $_error',
                  style: const TextStyle(fontSize: 12.5, color: AppColors.primaryText),
                ),
              )
            else if (_data != null) ...[
              // 5-Day Future Prediction
              const Text(
                '5-Day Weather Prediction',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.primaryText),
              ),
              const SizedBox(height: 8),
              if (_data!.forecast.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      WeatherTrendChart(points: _data!.forecast),
                      const SizedBox(height: 12),
                      ..._data!.forecast.map(
                        (pt) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Text(
                                  pt.label,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryText,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  '${pt.temperatureC.toStringAsFixed(0)}°C',
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  'RH ${pt.humidityPercent.toStringAsFixed(0)}%',
                                  style: const TextStyle(fontSize: 12, color: AppColors.secondaryText),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  '${pt.rainfallMm.toStringAsFixed(1)} mm',
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.darkGreen,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else
                Text(
                  _data!.forecastNote.isNotEmpty
                      ? _data!.forecastNote
                      : '5-day forecast currently unavailable.',
                  style: const TextStyle(fontSize: 12.5, color: AppColors.secondaryText),
                ),
              const SizedBox(height: 16),

              // El Niño / ENSO Threats Card
              _EnsoThreatCard(enso: _data!.enso),
              const SizedBox(height: 14),

              // Historical State Rainfall Context
              if ((_data!.climateSummary['available'] == true) &&
                  _data!.climateSummary['total_rainfall_mm'] != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${widget.stateName} Historical Rainfall Reference',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Historical 30-day average: ${_data!.climateSummary['total_rainfall_mm']} mm (Source: climate.db).',
                        style: const TextStyle(fontSize: 12, color: AppColors.secondaryText),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _MetricChip({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: AppColors.primaryGreen),
              const SizedBox(width: 4),
              Text(label, style: const TextStyle(fontSize: 11, color: AppColors.secondaryText)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.primaryText),
          ),
        ],
      ),
    );
  }
}

class _EnsoThreatCard extends StatelessWidget {
  final Map<String, dynamic> enso;

  const _EnsoThreatCard({required this.enso});

  @override
  Widget build(BuildContext context) {
    final status = (enso['status'] ?? 'Unavailable').toString();
    final isElNino = status.toLowerCase().contains('el ni');
    final isLaNina = status.toLowerCase().contains('la ni');
    final oni = enso['oni_value'];
    final season = (enso['season_label'] ?? '').toString();
    final summary = (enso['summary'] ?? 'Seasonal ENSO outlook unavailable.').toString();
    final source = (enso['source'] ?? 'NOAA CPC').toString();

    final threatText = isElNino
        ? 'El Niño Threat Watch: Warm Pacific SST anomalies (ONI >= +0.5°C) are historically linked with higher chances of below-normal monsoon rainfall and heat stress. Prioritise soil-moisture conservation, mulching, and scheduled irrigation.'
        : isLaNina
            ? 'La Niña Watch: Cool Pacific SST anomalies (ONI <= -0.5°C) are often associated with above-normal rainfall and humid spells. Monitor field drainage and fungal leaf-disease risk.'
            : 'Neutral ENSO Phase: No sustained El Niño or La Niña forcing. Follow local 5-day weather forecasts and standard crop management.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isElNino ? AppColors.subtleCream : AppColors.lightGreen,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isElNino ? AppColors.warningOrange.withValues(alpha: 0.45) : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isElNino ? Icons.warning_amber_rounded : Icons.public_rounded,
                color: isElNino ? AppColors.warningOrange : AppColors.darkGreen,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'El Niño & Seasonal Threat Outlook',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryText,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: isElNino ? AppColors.warningOrange : AppColors.darkGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            [
              if (oni != null) 'ONI Index: ${oni >= 0 ? '+' : ''}$oni°C',
              if (season.isNotEmpty) 'Season: $season',
              'Source: $source',
            ].join('  •  '),
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.secondaryText),
          ),
          const SizedBox(height: 8),
          Text(
            summary,
            style: const TextStyle(fontSize: 12.5, color: AppColors.primaryText, height: 1.4),
          ),
          const SizedBox(height: 6),
          Text(
            threatText,
            style: const TextStyle(fontSize: 12.5, color: AppColors.darkGreen, height: 1.4),
          ),
        ],
      ),
    );
  }
}
