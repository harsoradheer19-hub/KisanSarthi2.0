import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../models/expert_request_model.dart';

class RequestSubmittedScreen extends StatelessWidget {
  final ExpertRequestModel request;
  final VoidCallback onBackToHome;

  const RequestSubmittedScreen({
    super.key,
    required this.request,
    required this.onBackToHome,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            // Checkmark emblem with subtle radiating ticks
            Container(
              width: 112,
              height: 112,
              decoration: const BoxDecoration(
                color: AppColors.lightGreen,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_rounded, color: AppColors.darkGreen, size: 64),
            ),
            const SizedBox(height: 22),
            const Text(
              'Request Submitted\nSuccessfully!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: AppColors.darkGreen,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 12),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 28),
              child: Text(
                'Your request has been received.\nOur team will review it and connect you with an agricultural expert.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14.5, color: AppColors.secondaryText, height: 1.4),
              ),
            ),
            const SizedBox(height: 24),

            // Request ID & Status Card
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 22),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              decoration: BoxDecoration(
                color: AppColors.secondaryBackground,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: AppColors.lightGreen,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.description_rounded, color: AppColors.primaryGreen, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Request ID', style: TextStyle(fontSize: 12, color: AppColors.secondaryText)),
                        Text(
                          request.requestCode,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.primaryText),
                        ),
                      ],
                    ),
                  ),
                  Container(width: 1, height: 36, color: AppColors.divider),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Status', style: TextStyle(fontSize: 12, color: AppColors.secondaryText)),
                      const SizedBox(height: 3),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.lightGreen,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          request.status,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.darkGreen),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Spacer(),
            // Subtle green field wave footer matching reference
            SizedBox(
              height: 64,
              width: double.infinity,
              child: CustomPaint(painter: _MeadowFooterPainter()),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: ElevatedButton(
                onPressed: onBackToHome,
                child: const Text('Back to Home'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MeadowFooterPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final back = Paint()..color = AppColors.lightGreen;
    final front = Paint()..color = AppColors.primaryGreen.withOpacity(0.22);

    final p1 = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.4)
      ..quadraticBezierTo(size.width * 0.35, 0, size.width * 0.7, size.height * 0.35)
      ..quadraticBezierTo(size.width * 0.88, size.height * 0.5, size.width, size.height * 0.25)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(p1, back);

    final p2 = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.65)
      ..quadraticBezierTo(size.width * 0.45, size.height * 0.25, size.width, size.height * 0.55)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(p2, front);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
