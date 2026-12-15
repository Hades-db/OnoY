import 'package:flutter/material.dart';

/// Знак OnoY — тот же домик, что и на иконке приложения.
class OnoYLogo extends StatelessWidget {
  const OnoYLogo({super.key, this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/images/logo.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        // Рядом всегда написано «OnoY», второй раз читать вслух не нужно.
        excludeFromSemantics: true,
      );
}
