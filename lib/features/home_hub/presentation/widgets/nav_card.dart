import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/surface_card.dart';

/// Строка-карточка с итогом, которая открывает подробный экран.
class NavCard extends StatelessWidget {
  const NavCard({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
    this.note,
    this.isUrgent = false,
  });

  final IconData icon;
  final String title;
  final String value;
  final String? note;
  final bool isUrgent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SurfaceCard(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: isUrgent ? colors.dueSoft : colors.softPrimary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child:
                    Icon(icon, color: isUrgent ? colors.due : colors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(color: colors.textSecondary)),
                    Text(
                      value,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (note case final note?)
                      Text(
                        note,
                        style: TextStyle(
                          color: isUrgent ? colors.due : colors.textSecondary,
                          fontSize: 12,
                          fontWeight: isUrgent ? FontWeight.w700 : null,
                        ),
                      ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: colors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
