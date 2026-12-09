import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/crop_model.dart';
import '../models/store_product_model.dart';
import '../models/user_profile.dart';
import '../models/weather_model.dart';
import '../services/api_client.dart';
import '../services/kisan_services.dart';

enum AppStage {
  startingSplash,
  auth,
  postLoginIntro,
  mainApp,
}

class AppState extends ChangeNotifier {
  static const _tokenKey = 'ks_access_token';
  static const _profileKey = 'ks_profile_json';

  final ApiClient apiClient = ApiClient();
  late final KisanApiService api = KisanApiService(apiClient);

  AppStage stage = AppStage.startingSplash;
  int currentTabIndex = 0;

  UserProfile? profile;
  CurrentWeather? weather;
  String todaysInsight = 'Check soil moisture before your next irrigation.';
  List<CropModel> crops = [];
  List<CartItem> cartItems = [];
  bool isDashboardLoading = false;
  String? dashboardError;

  bool get isAuthenticated => profile != null && (apiClient.accessToken?.isNotEmpty ?? false);
  int get cartCount => cartItems.fold(0, (sum, item) => sum + item.quantity);

  /// Called once on app startup. Restores persisted session silently,
  /// and finishes the initial Starting Animation before routing.
  Future<void> initializeSession() async {
    final prefs = await SharedPreferences.getInstance();
    final savedToken = prefs.getString(_tokenKey);
    final savedProfileStr = prefs.getString(_profileKey);

    if (savedToken != null && savedToken.isNotEmpty) {
      apiClient.accessToken = savedToken;
      if (savedProfileStr != null) {
        try {
          profile = UserProfile.fromJson(jsonDecode(savedProfileStr) as Map<String, dynamic>);
        } catch (_) {}
      }
      try {
        profile = await api.getMe();
        await prefs.setString(_profileKey, jsonEncode(profile!.toJson()));
      } catch (e) {
        if (e is ApiException && (e.statusCode == 401 || e.code == 'invalid_token')) {
          await _clearLocalSession();
        }
      }
    }
  }

  /// Triggered ONLY when Animation 1 completes at app open.
  void completeStartupAnimation() {
    if (stage != AppStage.startingSplash) return;
    stage = isAuthenticated ? AppStage.mainApp : AppStage.auth;
    notifyListeners();
    if (stage == AppStage.mainApp) {
      refreshDashboardData();
    }
  }

  /// Triggered on successful login/signup/OTP verification.
  /// Plays Animation 1 (postLoginIntro) immediately before entering dashboard!
  Future<void> onLoginSuccess(AuthResult result) async {
    apiClient.accessToken = result.accessToken;
    profile = result.profile;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, result.accessToken);
    await prefs.setString(_profileKey, jsonEncode(result.profile.toJson()));

    currentTabIndex = 0;
    stage = AppStage.postLoginIntro;
    notifyListeners();
  }

  /// Triggered ONLY when Animation 1 completes after successful login.
  void completePostLoginAnimation() {
    if (stage != AppStage.postLoginIntro) return;
    stage = AppStage.mainApp;
    notifyListeners();
    refreshDashboardData();
  }

  void setTab(int index) {
    if (index == currentTabIndex) return;
    currentTabIndex = index;
    notifyListeners();
  }

  Future<void> refreshDashboardData() async {
    if (!isAuthenticated) return;
    isDashboardLoading = true;
    dashboardError = null;
    notifyListeners();
    try {
      final dash = await api.getDashboard();
      if (dash['weather'] is Map<String, dynamic>) {
        weather = CurrentWeather.fromJson(dash['weather'] as Map<String, dynamic>);
      }
      todaysInsight = (dash['todays_insight'] ?? todaysInsight).toString();
      crops = await api.listCrops();
      cartItems = await api.getCart();
    } catch (e) {
      dashboardError = e.toString();
    } finally {
      isDashboardLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshCrops() async {
    if (!isAuthenticated) return;
    crops = await api.listCrops();
    notifyListeners();
  }

  Future<void> refreshCart() async {
    if (!isAuthenticated) return;
    cartItems = await api.getCart();
    notifyListeners();
  }

  Future<void> updateLocalProfile(UserProfile updated) async {
    profile = updated;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_profileKey, jsonEncode(updated.toJson()));
    notifyListeners();
  }

  /// Logs out directly to Login screen WITHOUT replaying Starting Animation.
  Future<void> logout() async {
    await _clearLocalSession();
    currentTabIndex = 0;
    stage = AppStage.auth;
    notifyListeners();
  }

  Future<void> _clearLocalSession() async {
    apiClient.accessToken = null;
    profile = null;
    weather = null;
    crops = [];
    cartItems = [];
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_profileKey);
  }
}
