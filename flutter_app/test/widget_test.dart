import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:kisan_sarthi/core/constants/app_constants.dart';
import 'package:kisan_sarthi/core/theme/app_colors.dart';
import 'package:kisan_sarthi/core/theme/app_theme.dart';
import 'package:kisan_sarthi/core/widgets/app_bottom_nav.dart';
import 'package:kisan_sarthi/features/agri_store/product_detail_sheet.dart';
import 'package:kisan_sarthi/features/ask_expert/expert_request_detail_sheet.dart';
import 'package:kisan_sarthi/features/ask_sarthi/ask_sarthi_input_screen.dart';
import 'package:kisan_sarthi/features/auth/login_screen.dart';
import 'package:kisan_sarthi/features/dashboard/weather_outlook_sheet.dart';
import 'package:kisan_sarthi/models/expert_request_model.dart';
import 'package:kisan_sarthi/models/store_product_model.dart';
import 'package:kisan_sarthi/models/weather_model.dart';
import 'package:kisan_sarthi/providers/app_state.dart';
import 'package:kisan_sarthi/services/api_client.dart';
import 'package:kisan_sarthi/services/kisan_services.dart';

void main() {
  test('Fixed Kisan Sarthi colour palette matches specification', () {
    expect(AppColors.primaryGreen, const Color(0xFF198754));
    expect(AppColors.darkGreen, const Color(0xFF14532D));
    expect(AppColors.lightGreen, const Color(0xFFEAF5EC));
    expect(AppColors.background, const Color(0xFFFFFFFF));
    expect(AppColors.secondaryBackground, const Color(0xFFF8FBF8));
    expect(AppColors.primaryText, const Color(0xFF172B24));
  });

  testWidgets('Bottom navigation displays exact 5 required tabs', (tester) async {
    int selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          bottomNavigationBar: KisanBottomNav(
            currentIndex: selected,
            onTap: (i) => selected = i,
          ),
        ),
      ),
    );

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Upload Image'), findsOneWidget);
    expect(find.text('Ask Expert'), findsOneWidget);
    expect(find.text('Your Crop'), findsOneWidget);
    expect(find.text('Agri Store'), findsOneWidget);
  });

  testWidgets('Login screen renders Kisan Sarthi branding and form controls', (tester) async {
    final state = AppState();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: LoginScreen(appState: state),
      ),
    );

    expect(find.text('Kisan Sarthi'), findsOneWidget);
    expect(find.text('Welcome Back, Farmer!'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Continue with OTP'), findsOneWidget);
    expect(find.text('Sign Up'), findsOneWidget);
  });

  testWidgets('Ask Sarthi crop selector renders text-only options without crop images', (tester) async {
    final state = AppState();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: AskSarthiInputScreen(appState: state),
      ),
    );

    for (final crop in AppConstants.crops) {
      expect(find.text(crop), findsOneWidget);
    }
    expect(find.byType(Image), findsNothing);
    expect(find.text('Get Farming Advice'), findsOneWidget);
  });

  testWidgets('Product detail sheet renders both Add to Cart and Buy Now options', (tester) async {
    final state = AppState();
    const sampleProduct = StoreProduct(
      id: '1',
      slug: 'cotton-seeds',
      name: 'Cotton Seeds',
      category: 'Seeds',
      brand: 'AgriGen',
      sellerName: 'AgriGen',
      manufacturer: 'AgriGen Inputs Pvt Ltd',
      packSize: '450 g',
      priceInr: 850,
      targetCrops: ['Cotton'],
      problemTags: [],
      recommendationReason: 'For Cotton',
      description: 'Certified cotton seed pack.',
      usageInstructions: 'Sow with adequate moisture.',
      precautions: 'Keep dry before sowing.',
      imageKey: 'cotton-seeds',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () => ProductDetailSheet.show(ctx, state, sampleProduct),
              child: const Text('Open Product'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Product'));
    await tester.pumpAndSettle();

    expect(find.text('Add to Cart'), findsOneWidget);
    expect(find.text('Buy Now'), findsOneWidget);
    expect(find.text('Quantity'), findsOneWidget);
  });

  test('ApiClient treats 202 verification_required as ApiException without null profile crash', () async {
    final mockHttp = MockClient((_) async {
      return http.Response(
        '{"detail":{"code":"verification_required","message":"Please verify your email."}}',
        202,
        headers: {'content-type': 'application/json'},
      );
    });
    final service = KisanApiService(ApiClient(client: mockHttp));

    await expectLater(
      service.signup(
        fullName: 'Test Farmer',
        phone: '9876543210',
        email: 'test@example.com',
        password: 'Password123!',
        state: 'Maharashtra',
        district: 'Nashik',
        village: 'Sinnar',
        preferredLanguage: 'English',
      ),
      throwsA(
        isA<ApiException>()
            .having((e) => e.code, 'code', 'verification_required')
            .having((e) => e.statusCode, 'statusCode', 202),
      ),
    );
  });

  testWidgets('ExpertRequestSummaryCard renders detailed progress and expert message', (tester) async {
    const req = ExpertRequestModel(
      id: '1',
      requestCode: 'KS-2026-0434',
      fullName: 'Suresh Deshmukh',
      phone: '+919820110001',
      cropName: 'Wheat',
      problemCategory: 'Nutrient Deficiency',
      description: 'nutrient def',
      status: 'Assigned to Expert',
      assignedExpertName: 'Dr. Rajesh Kulkarni',
      expertNotes: 'Apply foliar zinc sulphate 0.5% after checking irrigation.',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: ExpertRequestSummaryCard(request: req, onTap: () {}),
        ),
      ),
    );

    expect(find.text('KS-2026-0434 • Wheat'), findsOneWidget);
    expect(find.text('Assigned to Expert'), findsOneWidget);
    expect(find.textContaining('Assigned to Dr. Rajesh Kulkarni'), findsOneWidget);
    expect(find.text('Message from Dr. Rajesh Kulkarni'), findsOneWidget);
    expect(find.text('Apply foliar zinc sulphate 0.5% after checking irrigation.'), findsOneWidget);
  });

  testWidgets('WeatherOutlookSheet renders current weather, 5-day prediction, and El Nino threat', (tester) async {
    final state = AppState();
    const outlook = WeatherOutlookData(
      current: CurrentWeather(
        available: true,
        location: 'Nashik, Maharashtra',
        temperatureC: 20,
        condition: 'Clear Sky',
        humidityPercent: 50,
        rainfallMm: 0,
        windSpeedMs: 3.4,
        farmingInsight: 'Check soil moisture before your next irrigation.',
      ),
      forecast: [
        WeatherTrendPoint(label: 'Dec 11', temperatureC: 22, humidityPercent: 48, rainfallMm: 0),
        WeatherTrendPoint(label: 'Dec 12', temperatureC: 24, humidityPercent: 52, rainfallMm: 1.5),
      ],
      forecastNote: '5-day OpenWeatherMap forecast',
      enso: {
        'status': 'El Niño',
        'oni_value': 2.73,
        'season_label': 'Sep–Nov 2026',
        'summary': 'Warm-phase ENSO conditions.',
        'source': 'NOAA CPC',
      },
      climateSummary: {'available': true, 'total_rainfall_mm': 12.4},
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: WeatherOutlookSheet(
            appState: state,
            location: 'Nashik, Maharashtra',
            stateName: 'Maharashtra',
            preloaded: outlook,
          ),
        ),
      ),
    );

    expect(find.text('Weather & Climate Outlook'), findsOneWidget);
    expect(find.text('5-Day Weather Prediction'), findsOneWidget);
    expect(find.text('El Niño & Seasonal Threat Outlook'), findsOneWidget);
    expect(find.text('El Niño'), findsOneWidget);
    expect(find.textContaining('ONI Index: +2.73°C'), findsOneWidget);
  });
}
