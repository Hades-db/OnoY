import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Белая карточка-подложка. Material нужен, чтобы были видны эффекты нажатия.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: context.colors.border),
      ),
      child: child,
    );
  }
}
