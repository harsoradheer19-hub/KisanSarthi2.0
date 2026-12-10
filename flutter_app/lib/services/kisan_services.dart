import 'dart:typed_data';
import '../models/advisory_model.dart';
import '../models/crop_model.dart';
import '../models/expert_request_model.dart';
import '../models/image_analysis_model.dart';
import '../models/store_product_model.dart';
import '../models/user_profile.dart';
import '../models/weather_model.dart';
import 'api_client.dart';

class AuthResult {
  final String accessToken;
  final String refreshToken;
  final UserProfile profile;

  const AuthResult({
    required this.accessToken,
    required this.refreshToken,
    required this.profile,
  });

  factory AuthResult.fromJson(Map<String, dynamic> json) {
    final rawProfile = json['profile'];
    if (rawProfile is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: 500,
        code: 'invalid_response',
        message: 'Unexpected server response during authentication. Please try again.',
      );
    }
    return AuthResult(
      accessToken: (json['access_token'] ?? '').toString(),
      refreshToken: (json['refresh_token'] ?? '').toString(),
      profile: UserProfile.fromJson(rawProfile),
    );
  }
}

class KisanApiService {
  final ApiClient client;
  KisanApiService(this.client);

  // ---------------- AUTH & PROFILE ----------------
  Future<AuthResult> login({required String identifier, required String password}) async {
    final data = await client.post('/api/v1/auth/login', body: {
      'identifier': identifier,
      'password': password,
    });
    return AuthResult.fromJson(data as Map<String, dynamic>);
  }

  Future<AuthResult> signup({
    required String fullName,
    required String phone,
    String? email,
    required String password,
    required String state,
    required String district,
    required String village,
    required String preferredLanguage,
  }) async {
    final data = await client.post('/api/v1/auth/signup', body: {
      'full_name': fullName,
      'phone': phone,
      'email': (email == null || email.trim().isEmpty) ? null : email.trim(),
      'password': password,
      'state': state,
      'district': district,
      'village': village,
      'preferred_language': preferredLanguage,
    });
    return AuthResult.fromJson(data as Map<String, dynamic>);
  }

  Future<void> sendOtp(String phone) async {
    await client.post('/api/v1/auth/otp/send', body: {'phone': phone});
  }

  Future<AuthResult> verifyOtp({required String phone, required String token}) async {
    final data = await client.post('/api/v1/auth/otp/verify', body: {'phone': phone, 'token': token});
    return AuthResult.fromJson(data as Map<String, dynamic>);
  }

  Future<void> forgotPassword(String email) async {
    await client.post('/api/v1/auth/forgot-password', body: {'email': email});
  }

  Future<UserProfile> getMe() async {
    final data = await client.get('/api/v1/auth/me');
    return UserProfile.fromJson(data as Map<String, dynamic>);
  }

  Future<UserProfile> updateProfile(Map<String, dynamic> updates) async {
    final data = await client.patch('/api/v1/auth/profile', body: updates);
    return UserProfile.fromJson(data as Map<String, dynamic>);
  }

  // ---------------- DASHBOARD & WEATHER ----------------
  Future<Map<String, dynamic>> getDashboard() async {
    final data = await client.get('/api/v1/dashboard');
    return Map<String, dynamic>.from(data as Map);
  }

  Future<CurrentWeather> getCurrentWeather(String location) async {
    final data = await client.get('/api/v1/weather/current', query: {'location': location});
    return CurrentWeather.fromJson(data as Map<String, dynamic>);
  }

  Future<WeatherOutlookData> getWeatherOutlook({
    required String location,
    String state = 'Maharashtra',
  }) async {
    final data = await client.get(
      '/api/v1/weather/outlook',
      query: {'location': location, 'state': state},
    );
    return WeatherOutlookData.fromJson(Map<String, dynamic>.from(data as Map));
  }

  // ---------------- ASK SARTHI (GROQ) ----------------
  Future<AdvisoryResult> askSarthi({
    required String crop,
    required String problem,
    required String duration,
    String additionalDetails = '',
    String? cropId,
    String? location,
    String language = 'English',
  }) async {
    final data = await client.post('/api/v1/advisory/ask', body: {
      'crop': crop,
      'problem': problem,
      'duration': duration,
      'additional_details': additionalDetails,
      'crop_id': cropId,
      'location': location,
      'language': language,
    });
    return AdvisoryResult.fromJson(data as Map<String, dynamic>);
  }

  // ---------------- UPLOAD IMAGE (GEMINI) ----------------
  Future<ImageAnalysisResult> analyzeCropImage({
    required String cropName,
    required Uint8List imageBytes,
    required String filename,
    String mimeType = 'image/jpeg',
    String notes = '',
  }) async {
    final data = await client.postMultipart(
      '/api/v1/vision/analyze',
      fields: {'crop_name': cropName, 'notes': notes},
      fileBytes: imageBytes,
      filename: filename,
      mimeType: mimeType,
    );
    return ImageAnalysisResult.fromJson(data as Map<String, dynamic>);
  }

  // ---------------- YOUR CROP & ANALYTICS ----------------
  Future<List<CropModel>> listCrops() async {
    final data = await client.get('/api/v1/crops');
    return (data as List).map((e) => CropModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<CropModel> addCrop({
    required String cropName,
    required String location,
    required String state,
    required String district,
    required DateTime sowingDate,
    int? expectedDurationDays,
    String notes = '',
  }) async {
    final data = await client.post('/api/v1/crops', body: {
      'crop_name': cropName,
      'location': location,
      'state': state,
      'district': district,
      'sowing_date': sowingDate.toIso8601String().split('T').first,
      if (expectedDurationDays != null) 'expected_duration_days': expectedDurationDays,
      'status': 'Growing',
      'notes': notes,
    });
    return CropModel.fromJson(data as Map<String, dynamic>);
  }

  Future<void> deleteCrop(String cropId) async {
    await client.delete('/api/v1/crops/$cropId');
  }

  Future<CropAnalytics> getCropAnalytics(String cropId, {int days = 7}) async {
    final data = await client.get('/api/v1/crops/$cropId/analytics', query: {'days': '$days'});
    return CropAnalytics.fromJson(data as Map<String, dynamic>);
  }

  Future<List<Map<String, dynamic>>> getRecentActivity() async {
    final data = await client.get('/api/v1/crops/activity');
    final list = (data as Map<String, dynamic>)['activities'] as List? ?? [];
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  // ---------------- EXPERT REQUESTS ----------------
  Future<String> uploadExpertImage({
    required Uint8List imageBytes,
    required String filename,
    String mimeType = 'image/jpeg',
  }) async {
    final data = await client.postMultipart(
      '/api/v1/expert/upload-image',
      fields: {},
      fileBytes: imageBytes,
      filename: filename,
      mimeType: mimeType,
    );
    return (data as Map<String, dynamic>)['url'].toString();
  }

  Future<ExpertRequestModel> submitExpertRequest({
    required String fullName,
    required String phone,
    required String email,
    required String state,
    required String district,
    required String village,
    required String cropName,
    required String problemCategory,
    required String description,
    List<String> imageUrls = const [],
  }) async {
    final data = await client.post('/api/v1/expert/requests', body: {
      'full_name': fullName,
      'phone': phone,
      'email': email,
      'state': state,
      'district': district,
      'village': village,
      'crop_name': cropName,
      'problem_category': problemCategory,
      'description': description,
      'image_urls': imageUrls,
    });
    return ExpertRequestModel.fromJson(data as Map<String, dynamic>);
  }

  Future<List<ExpertRequestModel>> listExpertRequests() async {
    final data = await client.get('/api/v1/expert/requests');
    return (data as List).map((e) => ExpertRequestModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  // ---------------- AGRI STORE ----------------
  Future<List<StoreProduct>> listProducts({
    String? category,
    String? search,
    String? crop,
    bool recommended = false,
  }) async {
    final query = <String, String>{};
    if (category != null && category.isNotEmpty && category != 'All') query['category'] = category;
    if (search != null && search.trim().isNotEmpty) query['search'] = search.trim();
    if (crop != null && crop.isNotEmpty) query['crop'] = crop;
    if (recommended) query['recommended'] = 'true';

    final data = await client.get('/api/v1/store/products', query: query.isEmpty ? null : query);
    return (data as List).map((e) => StoreProduct.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<CartItem>> getCart() async {
    final data = await client.get('/api/v1/store/cart');
    return (data as List).map((e) => CartItem.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> addToCart(String productId, {int quantity = 1}) async {
    await client.post('/api/v1/store/cart', body: {'product_id': productId, 'quantity': quantity});
  }

  Future<void> removeFromCart(String itemId) async {
    await client.delete('/api/v1/store/cart/$itemId');
  }

  Future<AgriOrder> placeOrder({
    List<Map<String, dynamic>> items = const [],
    bool fromCart = false,
    required String fullName,
    required String phone,
    required String deliveryAddress,
    String state = '',
    String district = '',
    String paymentMethod = 'cash_on_delivery',
    String notes = '',
  }) async {
    final data = await client.post('/api/v1/store/orders', body: {
      'items': items,
      'from_cart': fromCart,
      'full_name': fullName,
      'phone': phone,
      'delivery_address': deliveryAddress,
      'state': state,
      'district': district,
      'payment_method': paymentMethod,
      'notes': notes,
    });
    return AgriOrder.fromJson(data as Map<String, dynamic>);
  }

  Future<List<AgriOrder>> listOrders() async {
    final data = await client.get('/api/v1/store/orders');
    return (data as List).map((e) => AgriOrder.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<AgriOrder> cancelOrder(String orderId) async {
    final data = await client.patch('/api/v1/store/orders/$orderId/cancel');
    return AgriOrder.fromJson(data as Map<String, dynamic>);
  }
}
