import 'package:flutter/foundation.dart';

class AppConstants {
  AppConstants._();

  static const String appName = 'Kisan Sarthi';
  static const String tagline = 'Har Kisan Ka Sarthi';

  static String get apiBaseUrl {
    const envUrl = String.fromEnvironment('API_BASE_URL');
    if (envUrl.isNotEmpty) return envUrl;
    if (kIsWeb && kReleaseMode) return 'https://kisansarthi2-api.vercel.app';
    if (kIsWeb) return 'http://127.0.0.1:8000';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://127.0.0.1:8000';
  }

  static const List<String> crops = [
    'Cotton',
    'Rice',
    'Wheat',
    'Sugarcane',
    'Soybean',
    'Tomato',
    'Onion',
    'Groundnut',
    'Maize',
    'Other',
  ];

  static const List<String> registeredCropChoices = [
    'Cotton',
    'Rice',
    'Wheat',
    'Sugarcane',
    'Soybean',
    'Tomato',
    'Onion',
    'Groundnut',
    'Maize',
  ];

  static const List<String> problemCategories = [
    'Yellowing Leaves',
    'Pest Attack',
    'Leaf Spots',
    'Poor Plant Growth',
    'Wilting',
    'Nutrient Deficiency',
    'Irrigation Problem',
    'Flower or Fruit Drop',
    'Other Problem',
  ];

  static const List<String> durations = [
    'Today',
    '2–3 Days',
    '4–7 Days',
    '1–2 Weeks',
    'More than 2 Weeks',
  ];

  static const List<String> storeCategories = [
    'Seeds',
    'Fertilisers',
    'Pesticides',
    'Fungicides',
    'Biofertilisers',
    'Equipment',
  ];

  static const List<String> languages = [
    'English',
    'Hindi',
    'Marathi',
    'Gujarati',
    'Punjabi',
    'Telugu',
    'Tamil',
    'Kannada',
  ];

  static const Map<String, List<String>> statesAndDistricts = {
    'Maharashtra': ['Nashik', 'Pune', 'Nagpur', 'Thane', 'Mumbai', 'Jalgaon', 'Satara', 'Kolhapur'],
    'Madhya Pradesh': ['Indore', 'Bhopal', 'Ujjain', 'Jabalpur', 'Gwalior', 'Sagar'],
    'Gujarat': ['Ahmedabad', 'Rajkot', 'Surat', 'Vadodara', 'Bhavnagar', 'Junagadh'],
    'Punjab': ['Ludhiana', 'Amritsar', 'Patiala', 'Bathinda', 'Jalandhar'],
    'Uttar Pradesh': ['Lucknow', 'Kanpur', 'Varanasi', 'Agra', 'Meerut', 'Prayagraj'],
    'Rajasthan': ['Jaipur', 'Jodhpur', 'Kota', 'Udaipur', 'Bikaner'],
    'Karnataka': ['Bengaluru', 'Mysuru', 'Belagavi', 'Hubballi', 'Kalaburagi'],
    'Telangana': ['Hyderabad', 'Warangal', 'Nizamabad', 'Karimnagar', 'Khammam'],
    'Andhra Pradesh': ['Guntur', 'Vijayawada', 'Visakhapatnam', 'Kurnool', 'Tirupati'],
    'Tamil Nadu': ['Coimbatore', 'Madurai', 'Thanjavur', 'Salem', 'Tiruchirappalli'],
    'Haryana': ['Karnal', 'Hisar', 'Rohtak', 'Ambala', 'Sirsa'],
    'Bihar': ['Patna', 'Gaya', 'Muzaffarpur', 'Bhagalpur', 'Darbhanga'],
  };
}
