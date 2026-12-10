import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_top_bar.dart';
import '../../providers/app_state.dart';
import '../ask_sarthi/ask_sarthi_input_screen.dart';
import '../profile/profile_screen.dart';
import 'weather_outlook_sheet.dart';

class DashboardScreen extends StatelessWidget {
  final AppState appState;

  const DashboardScreen({super.key, required this.appState});

  void _openProfile(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ProfileScreen(appState: appState)),
    );
  }

  void _openAskSarthi(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AskSarthiInputScreen(appState: appState)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = appState.profile;
    final firstName = profile?.firstName ?? 'Farmer';
    final weather = appState.weather;
    final locationText = weather?.location.isNotEmpty == true
        ? weather!.location
        : (profile?.displayLocation ?? 'India');

    return RefreshIndicator(
      color: AppColors.primaryGreen,
      onRefresh: appState.refreshDashboardData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            KisanBrandAppBar(onProfileTap: () => _openProfile(context)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Namaste, $firstName!',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryText,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.waving_hand_rounded, color: AppColors.warningOrange, size: 22),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Your farming journey,\nsupported every day.',
                    style: TextStyle(
                      fontSize: 15,
                      color: AppColors.primaryText,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Weather Card
                  _WeatherCard(
                    weatherAvailable: weather?.available == true,
                    configurationRequired: weather?.configurationRequired == true,
                    temperatureText: weather?.temperatureC != null
                        ? '${weather!.temperatureC!.round()}°C'
                        : '--°C',
                    conditionText: weather?.condition.isNotEmpty == true
                        ? weather!.condition
                        : (weather?.configurationRequired == true
                            ? 'Weather Setup Needed'
                            : 'Loading Weather'),
                    locationText: locationText,
                    humidityText: weather?.humidityPercent != null ? '${weather!.humidityPercent}%' : '--%',
                    rainfallText: weather?.rainfallMm != null ? '${weather!.rainfallMm!.toStringAsFixed(0)} mm' : '-- mm',
                    statusMessage: weather?.message ?? '',
                    onTap: () => WeatherOutlookSheet.show(
                      context,
                      appState: appState,
                      location: locationText,
                      stateName: profile?.state.isNotEmpty == true ? profile!.state : 'Maharashtra',
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 2x2 Feature Cards Grid
                  Row(
                    children: [
                      Expanded(
                        child: _DashboardFeatureCard(
                          backgroundColor: AppColors.lightGreen,
                          icon: Icons.chat_bubble_rounded,
                          iconColor: AppColors.primaryGreen,
                          title: 'Ask Sarthi',
                          subtitle: 'Get personalised farming advice.',
                          arrowBg: AppColors.primaryGreen,
                          arrowColor: Colors.white,
                          onTap: () => _openAskSarthi(context),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _DashboardFeatureCard(
                          backgroundColor: AppColors.subtleCream,
                          icon: Icons.image_outlined,
                          iconColor: AppColors.darkGreen,
                          title: 'Upload Image',
                          subtitle: 'Scan crop diseases and issues.',
                          arrowBg: AppColors.lightGreen,
                          arrowColor: AppColors.darkGreen,
                          onTap: () => appState.setTab(1),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _DashboardFeatureCard(
                          backgroundColor: AppColors.lightGreen,
                          icon: Icons.shopping_cart_outlined,
                          iconColor: AppColors.primaryGreen,
                          title: 'Agri Store',
                          subtitle: 'Find farming essentials.',
                          arrowBg: AppColors.lightGreen,
                          arrowColor: AppColors.darkGreen,
                          onTap: () => appState.setTab(4),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _DashboardFeatureCard(
                          backgroundColor: AppColors.subtleCream,
                          icon: Icons.groups_rounded,
                          iconColor: AppColors.primaryGreen,
                          title: 'Ask Expert',
                          subtitle: 'Connect with farming professionals.',
                          arrowBg: AppColors.lightGreen,
                          arrowColor: AppColors.darkGreen,
                          onTap: () => appState.setTab(2),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Today's Farming Insight
                  Row(
                    children: [
                      const Icon(Icons.eco_rounded, color: AppColors.primaryGreen, size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          "Today's Farming Insight",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryText,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => appState.setTab(3),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'View Details',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primaryGreen,
                              ),
                            ),
                            SizedBox(width: 4),
                            Icon(Icons.arrow_forward_rounded, size: 15, color: AppColors.primaryGreen),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.lightGreen.withOpacity(0.75),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: const BoxDecoration(
                            color: AppColors.background,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.spa_rounded, color: AppColors.primaryGreen, size: 24),
                        ),
                        Container(
                          width: 1,
                          height: 38,
                          margin: const EdgeInsets.symmetric(horizontal: 14),
                          color: AppColors.border,
                        ),
                        Expanded(
                          child: Text(
                            appState.todaysInsight,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: AppColors.primaryText,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeatherCard extends StatelessWidget {
  final bool weatherAvailable;
  final bool configurationRequired;
  final String temperatureText;
  final String conditionText;
  final String locationText;
  final String humidityText;
  final String rainfallText;
  final String statusMessage;
  final VoidCallback? onTap;

  const _WeatherCard({
    required this.weatherAvailable,
    required this.configurationRequired,
    required this.temperatureText,
    required this.conditionText,
    required this.locationText,
    required this.humidityText,
    required this.rainfallText,
    required this.statusMessage,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const Icon(Icons.wb_sunny_rounded, color: AppColors.sunYellow, size: 34),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        temperatureText,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryText,
                          height: 1.1,
                        ),
                      ),
                      Text(
                        conditionText,
                        style: const TextStyle(fontSize: 12, color: AppColors.primaryText),
                      ),
                    ],
                  ),
                  Container(
                    width: 1,
                    height: 46,
                    margin: const EdgeInsets.symmetric(horizontal: 14),
                    color: AppColors.divider,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.location_on_rounded, color: AppColors.darkGreen, size: 15),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                locationText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primaryText,
                                ),
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.primaryGreen),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.water_drop_rounded, color: AppColors.primaryGreen, size: 14),
                            const SizedBox(width: 4),
                            Text(humidityText, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                            const SizedBox(width: 12),
                            const Icon(Icons.grain_rounded, color: AppColors.darkGreen, size: 14),
                            const SizedBox(width: 4),
                            Text(rainfallText, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (!weatherAvailable && statusMessage.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  configurationRequired
                      ? 'Live weather requires OPENWEATHERMAP_API_KEY in backend/.env.'
                      : statusMessage,
                  style: const TextStyle(fontSize: 11.5, color: AppColors.secondaryText),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardFeatureCard extends StatelessWidget {
  final Color backgroundColor;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Color arrowBg;
  final Color arrowColor;
  final VoidCallback onTap;

  const _DashboardFeatureCard({
    required this.backgroundColor,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.arrowBg,
    required this.arrowColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        height: 152,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: Icon(icon, color: iconColor, size: 38)),
            const Spacer(),
            Text(
              title,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryText,
              ),
            ),
            const SizedBox(height: 3),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.secondaryText,
                      height: 1.25,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: arrowBg,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.primaryGreen.withOpacity(0.25)),
                  ),
                  child: Icon(Icons.chevron_right_rounded, color: arrowColor, size: 18),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
