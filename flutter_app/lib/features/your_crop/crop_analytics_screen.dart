import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_bottom_nav.dart';
import '../../core/widgets/app_top_bar.dart';
import '../../core/widgets/section_heading.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/visual_thumbnails.dart';
import '../../models/crop_model.dart';
import '../../providers/app_state.dart';
import 'weather_chart.dart';

class CropAnalyticsScreen extends StatefulWidget {
  final AppState appState;
  final CropModel crop;

  const CropAnalyticsScreen({
    super.key,
    required this.appState,
    required this.crop,
  });

  @override
  State<CropAnalyticsScreen> createState() => _CropAnalyticsScreenState();
}

class _CropAnalyticsScreenState extends State<CropAnalyticsScreen> {
  int _selectedDays = 7;
  CropAnalytics? _analytics;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAnalytics();
  }

  Future<void> _loadAnalytics() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await widget.appState.api.getCropAnalytics(widget.crop.id, days: _selectedDays);
      if (mounted) setState(() => _analytics = res);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crop = _analytics?.crop ?? widget.crop;
    final fmt = DateFormat('dd MMM yyyy');

    return Scaffold(
      backgroundColor: AppColors.secondaryBackground,
      body: SafeArea(
        child: Column(
          children: [
            const SubPageAppBar(title: 'Crop Analytics'),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header Card
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.lightGreen,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          CropThumbnail(cropName: crop.cropName, size: 62),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  crop.cropName,
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    const Icon(Icons.location_on_outlined, size: 14, color: AppColors.primaryGreen),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(crop.location, style: const TextStyle(fontSize: 12.5)),
                                    ),
                                  ],
                                ),
                                Row(
                                  children: [
                                    const Icon(Icons.calendar_today_outlined, size: 14, color: AppColors.primaryGreen),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Sowing: ${fmt.format(crop.sowingDate)}',
                                      style: const TextStyle(fontSize: 12.5),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    if (_loading && _analytics == null)
                      const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: CircularProgressIndicator(color: AppColors.primaryGreen)),
                      )
                    else if (_error != null)
                      InfoBannerCard.error(title: 'Analytics Unavailable', message: _error!, onRetry: _loadAnalytics)
                    else if (_analytics != null) ...[
                      // Crop Growth Overview (Estimated)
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
                            const Text(
                              'Crop Growth Overview (Estimated)',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Growth Stage', style: TextStyle(fontSize: 11.5, color: AppColors.secondaryText)),
                                      Text(
                                        crop.estimatedGrowthStage,
                                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                                      ),
                                      const SizedBox(height: 8),
                                      const Text('Crop Age', style: TextStyle(fontSize: 11.5, color: AppColors.secondaryText)),
                                      Text(
                                        '${crop.cropAgeDays} Days',
                                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: 84,
                                  height: 84,
                                  child: CustomPaint(
                                    painter: GrowthRingPainter(progress: crop.estimatedProgressPercent / 100.0),
                                    child: Center(
                                      child: Text(
                                        '${crop.estimatedProgressPercent}%',
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.primaryText,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      const Text('Expected Duration', style: TextStyle(fontSize: 11.5, color: AppColors.secondaryText)),
                                      Text(
                                        '~ ${crop.expectedDurationDays} Days',
                                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: crop.estimatedProgressPercent / 100.0,
                                minHeight: 8,
                                backgroundColor: AppColors.lightGreen,
                                color: AppColors.primaryGreen,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _analytics!.progressDisclaimer,
                              style: const TextStyle(fontSize: 11, color: AppColors.secondaryText),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Weather Insights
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
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Weather Insights',
                                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                                  ),
                                ),
                                ...[7, 30, 90].map((d) {
                                  final active = _selectedDays == d;
                                  return Padding(
                                    padding: const EdgeInsets.only(left: 4),
                                    child: InkWell(
                                      onTap: () {
                                        if (_selectedDays != d) {
                                          setState(() => _selectedDays = d);
                                          _loadAnalytics();
                                        }
                                      },
                                      borderRadius: BorderRadius.circular(14),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: active ? AppColors.primaryGreen : AppColors.secondaryBackground,
                                          borderRadius: BorderRadius.circular(14),
                                          border: Border.all(color: active ? AppColors.primaryGreen : AppColors.border),
                                        ),
                                        child: Text(
                                          '$d Days',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: active ? Colors.white : AppColors.primaryText,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _WeatherMiniStat(
                                  icon: Icons.thermostat_rounded,
                                  value: _analytics!.currentTempC != null ? '${_analytics!.currentTempC!.round()}°C' : '--°C',
                                  label: 'Temp.',
                                ),
                                _WeatherMiniStat(
                                  icon: Icons.water_drop_rounded,
                                  value: _analytics!.currentHumidityPercent != null ? '${_analytics!.currentHumidityPercent!.round()}%' : '--%',
                                  label: 'Humidity',
                                ),
                                _WeatherMiniStat(
                                  icon: Icons.grain_rounded,
                                  value: _analytics!.currentRainfallMm != null ? '${_analytics!.currentRainfallMm!.round()} mm' : '-- mm',
                                  label: 'Rainfall',
                                ),
                                Flexible(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.location_on_rounded, size: 15, color: AppColors.primaryGreen),
                                      const SizedBox(width: 2),
                                      Flexible(
                                        child: Text(
                                          _analytics!.weatherLocation,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            if (_analytics!.weatherTrend.isNotEmpty)
                              WeatherTrendChart(points: _analytics!.weatherTrend)
                            else
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.secondaryBackground,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _analytics!.weatherDataNote.isNotEmpty
                                      ? _analytics!.weatherDataNote
                                      : _analytics!.weatherStatusMessage,
                                  style: const TextStyle(fontSize: 12, color: AppColors.secondaryText),
                                ),
                              ),
                            if (_analytics!.weatherTrend.isNotEmpty && _analytics!.weatherDataNote.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                _analytics!.weatherDataNote,
                                style: const TextStyle(fontSize: 11, color: AppColors.secondaryText),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Temperature Suitability
                      _TemperatureSuitabilityCard(suitability: _analytics!.temperatureSuitability, cropName: crop.cropName),
                      const SizedBox(height: 14),

                      // Seasonal Climate Outlook (NOAA ENSO)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.public_rounded, color: AppColors.primaryGreen, size: 24),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Seasonal Climate Outlook',
                                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Text('ENSO Status: ', style: TextStyle(fontSize: 12.5)),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.lightGreen,
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          _analytics!.ensoOutlook.status,
                                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.darkGreen),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _analytics!.ensoOutlook.summary,
                                    style: const TextStyle(fontSize: 12, color: AppColors.secondaryText),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  'Source: ${_analytics!.ensoOutlook.source}',
                                  style: const TextStyle(fontSize: 11, color: AppColors.secondaryText),
                                ),
                                Text(
                                  'Updated: ${_analytics!.ensoOutlook.updated}',
                                  style: const TextStyle(fontSize: 11, color: AppColors.secondaryText),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      if (_analytics!.climateReference != null) ...[
                        _ClimateReferenceCard(climateRef: _analytics!.climateReference!),
                        const SizedBox(height: 14),
                      ],

                      const SectionHeading(title: 'Recent Crop Advisories'),
                      const SizedBox(height: 8),
                      if (_analytics!.recentAdvisories.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Text(
                            'No Ask Sarthi advisories recorded for ${crop.cropName} yet.',
                            style: const TextStyle(fontSize: 12.5, color: AppColors.secondaryText),
                          ),
                        )
                      else
                        ..._analytics!.recentAdvisories.map((adv) => Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.chat_bubble_outline_rounded, color: AppColors.primaryGreen, size: 18),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      '${adv['problem_type'] ?? 'Advisory'} (${adv['duration'] ?? ''})',
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ],
                              ),
                            )),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: KisanBottomNav(
        currentIndex: widget.appState.currentTabIndex,
        onTap: (idx) {
          widget.appState.setTab(idx);
          Navigator.of(context).popUntil((route) => route.isFirst);
        },
      ),
    );
  }
}

class _WeatherMiniStat extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  const _WeatherMiniStat({required this.icon, required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: AppColors.primaryGreen),
        const SizedBox(width: 4),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
            Text(label, style: const TextStyle(fontSize: 10.5, color: AppColors.secondaryText)),
          ],
        ),
      ],
    );
  }
}

class _TemperatureSuitabilityCard extends StatelessWidget {
  final TemperatureSuitability suitability;
  final String cropName;
  const _TemperatureSuitabilityCard({required this.suitability, required this.cropName});

  @override
  Widget build(BuildContext context) {
    final isWithin = suitability.status == 'Within Range';
    final minPos = ((suitability.suitableMinC - 10) / 30).clamp(0.0, 1.0);
    final maxPos = ((suitability.suitableMaxC - 10) / 30).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.thermostat_rounded, size: 18, color: AppColors.primaryGreen),
              SizedBox(width: 6),
              Text('Temperature Suitability', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    suitability.currentTempC != null ? '${suitability.currentTempC!.round()}°C' : '--°C',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const Text('Current Temperature', style: TextStyle(fontSize: 11, color: AppColors.secondaryText)),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Suitable Range (For $cropName)', style: const TextStyle(fontSize: 11, color: AppColors.secondaryText)),
                    Text(
                      '${suitability.suitableMinC.round()}°C – ${suitability.suitableMaxC.round()}°C',
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: isWithin ? AppColors.lightGreen : AppColors.precautionBackground,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  suitability.status,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: isWithin ? AppColors.darkGreen : AppColors.warningOrange,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              return Stack(
                alignment: Alignment.centerLeft,
                children: [
                  Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: AppColors.divider,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Positioned(
                    left: w * minPos,
                    width: (w * (maxPos - minPos)).clamp(12, w),
                    child: Container(
                      height: 8,
                      decoration: BoxDecoration(
                        color: AppColors.primaryGreen,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 4),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('10°C', style: TextStyle(fontSize: 10.5, color: AppColors.secondaryText)),
              Text('40°C', style: TextStyle(fontSize: 10.5, color: AppColors.secondaryText)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            suitability.note,
            style: const TextStyle(fontSize: 11, color: AppColors.secondaryText),
          ),
        ],
      ),
    );
  }
}

class _ClimateReferenceCard extends StatelessWidget {
  final Map<String, dynamic> climateRef;
  const _ClimateReferenceCard({required this.climateRef});

  @override
  Widget build(BuildContext context) {
    final lpa = climateRef['current_month_lpa_mm'];
    final imd = climateRef['imd_2025_grid'] as Map<String, dynamic>?;
    final ndvi = climateRef['regional_ndvi'] as Map<String, dynamic>?;

    if (lpa == null && imd == null && ndvi == null) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.water_rounded, size: 18, color: AppColors.primaryGreen),
              SizedBox(width: 6),
              Text(
                'Regional Climate Reference (IMD & Satellite)',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (lpa != null)
            _RefRow(
              label: 'Monthly Normal Rainfall (LPA)',
              value: '$lpa mm (${climateRef['state'] ?? 'State'})',
            ),
          if (imd != null)
            _RefRow(
              label: 'IMD 2025 Grid Total',
              value: '${imd['annual_total_mm']} mm (${imd['rainy_days_count']} rainy days)',
            ),
          if (ndvi != null)
            _RefRow(
              label: 'Regional NDVI (${ndvi['region']})',
              value: '${ndvi['mean_ndvi']} (composite ${ndvi['composite_end']})',
            ),
          const SizedBox(height: 4),
          const Text(
            'Historical state/regional datasets for reference planning, not plot-level sensor readings.',
            style: TextStyle(fontSize: 11, color: AppColors.secondaryText),
          ),
        ],
      ),
    );
  }
}

class _RefRow extends StatelessWidget {
  final String label;
  final String value;
  const _RefRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.secondaryText))),
          Text(value, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.primaryText)),
        ],
      ),
    );
  }
}
