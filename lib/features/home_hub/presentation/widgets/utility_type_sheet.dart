import 'package:flutter/material.dart';

import '../../../../shared/models/utility_account.dart';
import 'utility_icon.dart';

/// Выбор услуги или налога, который нужно подключить.
Future<UtilityType?> showUtilityTypeSheet(
  BuildContext context,
  UtilityCategory category,
) {
  return showModalBottomSheet<UtilityType>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.8,
    ),
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final type in UtilityType.values)
            if (type.category == category)
              ListTile(
                leading: UtilityIcon(type: type),
                title: Text(type.label),
                subtitle: type == UtilityType.combined
                    ? const Text('Вода, тепло, газ и мусор одним платежом')
                    : null,
                onTap: () => Navigator.of(context).pop(type),
              ),
        ],
      ),
    ),
  );
}
