import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/models/property.dart';

enum PropertyAction { select, edit, delete }

/// Верхняя строка главного экрана: выбранный объект и «Добавить объект».
class PropertySelector extends StatelessWidget {
  const PropertySelector({
    super.key,
    required this.selected,
    required this.onOpen,
    required this.onAdd,
  });

  final Property selected;
  final VoidCallback onOpen;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Material(
              color: context.colors.surface,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: context.colors.primary, width: 1.5),
              ),
              child: InkWell(
                onTap: onOpen,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              selected.address.isEmpty
                                  ? 'Выбранный объект'
                                  : selected.address,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.colors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              selected.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.colors.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.expand_more, color: context.colors.primary),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: onAdd,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              textStyle: const TextStyle(
                fontSize: 13,
                height: 1.25,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text(
              '+ Добавить\nобъект',
              textAlign: TextAlign.center,
              semanticsLabel: 'Добавить объект',
            ),
          ),
        ],
      ),
    );
  }
}

/// Список объектов: выбрать, изменить или удалить.
Future<(PropertyAction, Property)?> showPropertySheet(
  BuildContext context, {
  required List<Property> properties,
  required int? selectedId,
}) {
  return showModalBottomSheet<(PropertyAction, Property)>(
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
          for (final property in properties)
            ListTile(
              selected: property.id == selectedId,
              leading: Icon(
                property.id == selectedId
                    ? Icons.check_circle
                    : Icons.home_outlined,
              ),
              title: Text(property.name),
              subtitle:
                  property.address.isEmpty ? null : Text(property.address),
              onTap: () =>
                  Navigator.of(context).pop((PropertyAction.select, property)),
              trailing: PopupMenuButton<PropertyAction>(
                tooltip: 'Действия: ${property.name}',
                onSelected: (action) =>
                    Navigator.of(context).pop((action, property)),
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: PropertyAction.edit,
                    child: Text('Изменить'),
                  ),
                  PopupMenuItem(
                    value: PropertyAction.delete,
                    child: Text('Удалить'),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}
