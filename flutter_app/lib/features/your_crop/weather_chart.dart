import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../models/weather_model.dart';

class GrowthRingPainter extends CustomPainter {
  final double progress;
  GrowthRingPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 6;

    final trackPaint = Paint()
      ..color = AppColors.lightGreen
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9;
    canvas.drawCircle(center, radius, trackPaint);

    final activePaint = Paint()
      ..color = AppColors.primaryGreen
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant GrowthRingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class WeatherTrendChart extends StatelessWidget {
  final List<WeatherTrendPoint> points;
  const WeatherTrendChart({super.key, required this.points});

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _LegendDot(color: AppColors.primaryGreen, label: 'Temperature (°C)'),
            SizedBox(width: 12),
            _LegendDot(color: AppColors.warningOrange, label: 'Rainfall (mm)'),
            SizedBox(width: 12),
            _LegendDot(color: Color(0xFF2563EB), label: 'Humidity (%)'),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 140,
          width: double.infinity,
          child: CustomPaint(
            painter: _WeatherChartPainter(points: points),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: points
              .map(
                (p) => Text(
                  p.label,
                  style: const TextStyle(fontSize: 10.5, color: AppColors.secondaryText),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 10.5, color: AppColors.primaryText)),
      ],
    );
  }
}

class _WeatherChartPainter extends CustomPainter {
  final List<WeatherTrendPoint> points;
  _WeatherChartPainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = AppColors.divider
      ..strokeWidth = 1;

    const maxVal = 100.0;
    for (final frac in [0.0, 0.5, 1.0]) {
      final y = size.height * frac;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    void drawSeries(List<double> values, Color color) {
      if (values.length < 2) return;
      final linePaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      final dotPaint = Paint()..color = color;

      final path = Path();
      final stepX = size.width / (values.length - 1);
      for (int i = 0; i < values.length; i++) {
        final x = i * stepX;
        final clamped = values[i].clamp(0, maxVal);
        final y = size.height - ((clamped / maxVal) * size.height);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
        canvas.drawCircle(Offset(x, y), 3, dotPaint);
      }
      canvas.drawPath(path, linePaint);
    }

    drawSeries(points.map((e) => e.humidityPercent).toList(), const Color(0xFF2563EB));
    drawSeries(points.map((e) => e.temperatureC).toList(), AppColors.primaryGreen);
    drawSeries(points.map((e) => e.rainfallMm).toList(), AppColors.warningOrange);
  }

  @override
  bool shouldRepaint(covariant _WeatherChartPainter oldDelegate) =>
      oldDelegate.points != points;
}
