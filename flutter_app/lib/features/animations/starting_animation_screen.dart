import 'dart:async';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/kisan_logo.dart';

/// Animation 1: Starting / Brand Intro Animation.
/// Used ONLY on:
/// 1) Initial application open in a new session.
/// 2) Immediately after successful login, before entering Farmer Dashboard.
class StartingAnimationScreen extends StatefulWidget {
  final VoidCallback onFinished;

  const StartingAnimationScreen({super.key, required this.onFinished});

  @override
  State<StartingAnimationScreen> createState() => _StartingAnimationScreenState();
}

class _StartingAnimationScreenState extends State<StartingAnimationScreen>
    with SingleTickerProviderStateMixin {
  VideoPlayerController? _controller;
  late final AnimationController _fallbackCtrl;
  bool _videoReady = false;
  bool _videoFailed = false;
  bool _completed = false;
  Timer? _safetyTimer;

  @override
  void initState() {
    super.initState();
    _fallbackCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    );
    _initVideo();
    // Safety cap in case a platform video controller stalls
    _safetyTimer = Timer(const Duration(milliseconds: 5400), _finishOnce);
  }

  Future<void> _initVideo() async {
    try {
      final ctrl = VideoPlayerController.asset('assets/videos/starting_animation.mp4');
      _controller = ctrl;
      await ctrl.initialize();
      await ctrl.setVolume(0);
      await ctrl.setLooping(false);
      ctrl.addListener(_onVideoTick);
      if (!mounted) return;
      setState(() => _videoReady = true);
      await ctrl.play();
    } catch (_) {
      if (!mounted) return;
      setState(() => _videoFailed = true);
      _fallbackCtrl.forward().whenComplete(_finishOnce);
    }
  }

  void _onVideoTick() {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    final dur = ctrl.value.duration;
    final pos = ctrl.value.position;
    if (dur > Duration.zero && pos >= dur - const Duration(milliseconds: 80)) {
      _finishOnce();
    }
  }

  void _finishOnce() {
    if (_completed || !mounted) return;
    _completed = true;
    _safetyTimer?.cancel();
    widget.onFinished();
  }

  @override
  void dispose() {
    _safetyTimer?.cancel();
    _controller?.removeListener(_onVideoTick);
    _controller?.dispose();
    _fallbackCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.secondaryBackground,
      body: Center(
        child: _videoReady && !_videoFailed && _controller != null
            ? AspectRatio(
                aspectRatio: _controller!.value.aspectRatio > 0
                    ? _controller!.value.aspectRatio
                    : 9 / 16,
                child: VideoPlayer(_controller!),
              )
            : _StartingFallbackAnimation(animation: _fallbackCtrl),
      ),
    );
  }
}

class _StartingFallbackAnimation extends StatelessWidget {
  final Animation<double> animation;
  const _StartingFallbackAnimation({required this.animation});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final t = animation.value;
        final sproutScale = (t * 1.4).clamp(0.3, 1.0);
        final brandOpacity = ((t - 0.45) / 0.35).clamp(0.0, 1.0);
        return Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Transform.scale(
                scale: sproutScale,
                child: Container(
                  width: 156,
                  height: 156,
                  decoration: const BoxDecoration(
                    color: AppColors.lightGreen,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: const KisanEmblem(size: 108),
                ),
              ),
              const SizedBox(height: 24),
              Opacity(
                opacity: brandOpacity,
                child: const Column(
                  children: [
                    Text(
                      'Kisan Sarthi',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: AppColors.darkGreen,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      '— Har Kisan Ka Sarthi —',
                      style: TextStyle(
                        fontSize: 14,
                        fontStyle: FontStyle.italic,
                        color: AppColors.primaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
