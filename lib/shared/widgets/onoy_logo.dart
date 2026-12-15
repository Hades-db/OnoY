import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Знак OnoY: буква «О» с галочкой внутри.
class OnoYLogo extends StatelessWidget {
  const OnoYLogo({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _LogoPainter());
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32);
    canvas.drawRRect(
      RRect.fromLTRBR(0, 0, 32, 32, const Radius.circular(8)),
      Paint()..color = AppColors.primary,
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawCircle(
      const Offset(16, 16),
      8,
      stroke..color = AppColors.surface,
    );
    canvas.drawPath(
      Path()
        ..moveTo(12.5, 16.5)
        ..lineTo(15, 19)
        ..lineTo(20, 13.5),
      stroke..color = AppColors.accent,
    );
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) => false;
}
