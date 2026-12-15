import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/models/utility_account.dart';

class UtilityIcon extends StatelessWidget {
  const UtilityIcon({super.key, required this.type});

  final UtilityType type;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: context.colors.softPrimary,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
          switch (type) {
            UtilityType.electricity => Icons.bolt_outlined,
            UtilityType.gas => Icons.local_fire_department_outlined,
            UtilityType.waste => Icons.delete_outline,
            UtilityType.internet => Icons.wifi_outlined,
          },
          color: context.colors.primary),
    );
  }
}
