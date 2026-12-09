import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../core/theme/app_colors.dart';

/// Animation 2: AI Processing / Loading Animation.
/// Used EXCLUSIVELY while an AI API request (Groq advisory or Gemini image analysis)
/// is actively running. Tied directly to the request lifecycle.
class AiLoadingOverlay extends StatefulWidget {
  final String message;
  final VoidCallback? onCancel;

  const AiLoadingOverlay({
    super.key,
    required this.message,
    this.onCancel,
  });

  @override
  State<AiLoadingOverlay> createState() => _AiLoadingOverlayState();
}

class _AiLoadingOverlayState extends State<AiLoadingOverlay>
    with SingleTickerProviderStateMixin {
  VideoPlayerController? _controller;
  late final AnimationController _fallbackCtrl;
  bool _videoReady = false;
  bool _videoFailed = false;

  @override
  void initState() {
    super.initState();
    _fallbackCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
    _initVideo();
  }

  Future<void> _initVideo() async {
    try {
      final ctrl = VideoPlayerController.asset('assets/videos/loading_animation.mp4');
      _controller = ctrl;
      await ctrl.initialize();
      await ctrl.setVolume(0);
      await ctrl.setLooping(true);
      if (!mounted) return;
      setState(() => _videoReady = true);
      await ctrl.play();
    } catch (_) {
      if (!mounted) return;
      setState(() => _videoFailed = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _fallbackCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.secondaryBackground,
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (_videoReady && !_videoFailed && _controller != null) ...[
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: AspectRatio(
                  aspectRatio: _controller!.value.aspectRatio > 0
                      ? _controller!.value.aspectRatio
                      : 9 / 16,
                  child: VideoPlayer(_controller!),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ] else ...[
            _LoadingFallbackGraphic(controller: _fallbackCtrl),
            const SizedBox(height: 24),
          ],
          Text(
            widget.message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryText,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Please wait while we process your request...',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppColors.secondaryText),
          ),
          if (widget.onCancel != null) ...[
            const SizedBox(height: 22),
            SizedBox(
              width: 160,
              child: OutlinedButton(
                onPressed: widget.onCancel,
                child: const Text('Cancel'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LoadingFallbackGraphic extends StatelessWidget {
  final AnimationController controller;
  const _LoadingFallbackGraphic({required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return CustomPaint(
          size: const Size(168, 168),
          painter: _AiNodesPainter(progress: controller.value),
        );
      },
    );
  }
}

class _AiNodesPainter extends CustomPainter {
  final double progress;
  _AiNodesPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final bgPaint = Paint()..color = AppColors.lightGreen;
    canvas.drawCircle(center, size.width * 0.42, bgPaint);

    final arcPaint = Paint()
      ..color = AppColors.primaryGreen
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    final angle = progress * 2 * math.pi;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: size.width * 0.44),
      angle,
      math.pi * 0.65,
      false,
      arcPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: size.width * 0.36),
      -angle,
      math.pi * 0.55,
      false,
      arcPaint..color = AppColors.darkGreen.withOpacity(0.65),
    );

    // Leaves in center
    final leafPaint = Paint()..color = AppColors.primaryGreen;
    final leftLeaf = Path()
      ..moveTo(center.dx, center.dy + 12)
      ..quadraticBezierTo(center.dx - 24, center.dy - 2, center.dx - 18, center.dy - 20)
      ..quadraticBezierTo(center.dx - 2, center.dy - 12, center.dx, center.dy + 12);
    canvas.drawPath(leftLeaf, leafPaint);

    final rightLeaf = Path()
      ..moveTo(center.dx, center.dy + 12)
      ..quadraticBezierTo(center.dx + 24, center.dy - 2, center.dx + 18, center.dy - 20)
      ..quadraticBezierTo(center.dx + 2, center.dy - 12, center.dx, center.dy + 12);
    canvas.drawPath(rightLeaf, leafPaint..color = AppColors.darkGreen);
  }

  @override
  bool shouldRepaint(covariant _AiNodesPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
