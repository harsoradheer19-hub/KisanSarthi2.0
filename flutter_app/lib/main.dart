import 'package:flutter/material.dart';

import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/app_bottom_nav.dart';
import 'core/widgets/responsive_shell.dart';
import 'features/agri_store/agri_store_screen.dart';
import 'features/animations/starting_animation_screen.dart';
import 'features/ask_expert/ask_expert_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/upload_image/upload_image_screen.dart';
import 'features/your_crop/your_crop_screen.dart';
import 'providers/app_state.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KisanSarthiApp());
}

class KisanSarthiApp extends StatefulWidget {
  const KisanSarthiApp({super.key});

  @override
  State<KisanSarthiApp> createState() => _KisanSarthiAppState();
}

class _KisanSarthiAppState extends State<KisanSarthiApp> {
  final AppState _appState = AppState();
  late final Future<void> _sessionInitFuture;

  @override
  void initState() {
    super.initState();
    _sessionInitFuture = _appState.initializeSession();
  }

  @override
  void dispose() {
    _appState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kisan Sarthi — Har Kisan Ka Sarthi',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      builder: (context, child) => ResponsiveShell(
        child: child ?? const SizedBox.shrink(),
      ),
      home: AnimatedBuilder(
        animation: _appState,
        builder: (context, _) {
          Widget screen;
          switch (_appState.stage) {
            case AppStage.startingSplash:
              screen = StartingAnimationScreen(
                key: const ValueKey('startup_animation'),
                onFinished: () async {
                  await _sessionInitFuture;
                  _appState.completeStartupAnimation();
                },
              );
              break;
            case AppStage.auth:
              screen = LoginScreen(appState: _appState);
              break;
            case AppStage.postLoginIntro:
              screen = StartingAnimationScreen(
                key: const ValueKey('post_login_animation'),
                onFinished: _appState.completePostLoginAnimation,
              );
              break;
            case AppStage.mainApp:
              screen = _MainFarmerShell(appState: _appState);
              break;
          }
          return screen;
        },
      ),
    );
  }
}

class _MainFarmerShell extends StatelessWidget {
  final AppState appState;
  const _MainFarmerShell({required this.appState});

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardScreen(appState: appState),
      UploadImageScreen(appState: appState),
      AskExpertScreen(appState: appState),
      YourCropScreen(appState: appState),
      AgriStoreScreen(appState: appState),
    ];

    return Scaffold(
      backgroundColor: AppColors.secondaryBackground,
      body: SafeArea(
        child: IndexedStack(
          index: appState.currentTabIndex,
          children: pages,
        ),
      ),
      bottomNavigationBar: KisanBottomNav(
        currentIndex: appState.currentTabIndex,
        onTap: appState.setTab,
      ),
    );
  }
}
