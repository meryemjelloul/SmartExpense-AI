import 'package:flutter/material.dart';
import '../utils/app_colors.dart';

class HeaderWaves extends StatelessWidget {
  const HeaderWaves({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _WavesPainter(),
      child: const SizedBox.expand(),
    );
  }
}

class _WavesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Vague blanche légèrement ondulée
    final wave = Path()
      ..moveTo(0, h * 0.88)
      ..cubicTo(
        w * 0.12, h * 0.84,
        w * 0.20, h * 0.83,
        w * 0.32, h * 0.85,
      )
      ..cubicTo(
        w * 0.45, h * 0.88,
        w * 0.52, h * 0.91,
        w * 0.64, h * 0.86,
      )
      ..cubicTo(
        w * 0.76, h * 0.81,
        w * 0.88, h * 0.77,
        w, h * 0.73,
      )
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      wave,
      Paint()
        ..color = AppColors.background
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _WavesPainter oldDelegate) => false;
}