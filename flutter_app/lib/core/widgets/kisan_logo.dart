import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class KisanEmblem extends StatelessWidget {
  final double size;
  const KisanEmblem({super.key, this.size = 44});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _KisanEmblemPainter(),
    );
  }
}

class _KisanEmblemPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Golden sun arc
    final sunPaint = Paint()
      ..color = AppColors.sunYellow
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.055
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.56), width: w * 0.68, height: h * 0.68),
      3.35,
      2.75,
      false,
      sunPaint,
    );

    // Left dark green hill
    final hillDark = Paint()..color = AppColors.darkGreen;
    final leftHill = Path()
      ..moveTo(w * 0.08, h * 0.72)
      ..quadraticBezierTo(w * 0.36, h * 0.58, w * 0.62, h * 0.78)
      ..quadraticBezierTo(w * 0.34, h * 0.88, w * 0.08, h * 0.72)
      ..close();
    canvas.drawPath(leftHill, hillDark);

    // Right primary green hill
    final hillPrimary = Paint()..color = AppColors.primaryGreen;
    final rightHill = Path()
      ..moveTo(w * 0.36, h * 0.78)
      ..quadraticBezierTo(w * 0.65, h * 0.56, w * 0.92, h * 0.72)
      ..quadraticBezierTo(w * 0.64, h * 0.90, w * 0.36, h * 0.78)
      ..close();
    canvas.drawPath(rightHill, hillPrimary);

    // Stem
    final stemPaint = Paint()
      ..color = AppColors.darkGreen
      ..strokeWidth = w * 0.06
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.5, h * 0.74), Offset(w * 0.5, h * 0.36), stemPaint);

    // Leaves
    final leafPaint = Paint()..color = AppColors.primaryGreen;
    void drawLeaf(Offset base, Offset tip, Offset ctrl1, Offset ctrl2) {
      final p = Path()
        ..moveTo(base.dx, base.dy)
        ..quadraticBezierTo(ctrl1.dx, ctrl1.dy, tip.dx, tip.dy)
        ..quadraticBezierTo(ctrl2.dx, ctrl2.dy, base.dx, base.dy)
        ..close();
      canvas.drawPath(p, leafPaint);
    }

    drawLeaf(
      Offset(w * 0.5, h * 0.55),
      Offset(w * 0.25, h * 0.42),
      Offset(w * 0.36, h * 0.40),
      Offset(w * 0.32, h * 0.56),
    );
    drawLeaf(
      Offset(w * 0.5, h * 0.52),
      Offset(w * 0.75, h * 0.39),
      Offset(w * 0.62, h * 0.37),
      Offset(w * 0.68, h * 0.54),
    );
    drawLeaf(
      Offset(w * 0.5, h * 0.40),
      Offset(w * 0.5, h * 0.19),
      Offset(w * 0.40, h * 0.28),
      Offset(w * 0.60, h * 0.28),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class KisanBrandLockup extends StatelessWidget {
  final bool centered;
  final double emblemSize;

  const KisanBrandLockup({
    super.key,
    this.centered = false,
    this.emblemSize = 44,
  });

  @override
  Widget build(BuildContext context) {
    if (centered) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          KisanEmblem(size: emblemSize),
          const SizedBox(height: 6),
          const Text(
            'Kisan Sarthi',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: AppColors.darkGreen,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            '— Har Kisan Ka Sarthi —',
            style: TextStyle(
              fontSize: 12,
              fontStyle: FontStyle.italic,
              color: AppColors.darkGreen,
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        KisanEmblem(size: emblemSize),
        const SizedBox(width: 10),
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Kisan Sarthi',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.darkGreen,
                height: 1.1,
              ),
            ),
            Text(
              '— Har Kisan Ka Sarthi —',
              style: TextStyle(
                fontSize: 11,
                fontStyle: FontStyle.italic,
                color: AppColors.secondaryText,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
