import 'package:flutter/material.dart';

import '../../../../shared/models/property.dart';

class PropertyDraft {
  const PropertyDraft({required this.name, required this.address});

  final String name;
  final String address;
}

class PropertyDialog extends StatefulWidget {
  const PropertyDialog({super.key, this.property});

  /// Если передан, форма открывается для изменения.
  final Property? property;

  @override
  State<PropertyDialog> createState() => _PropertyDialogState();
}

class _PropertyDialogState extends State<PropertyDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(
    text: widget.property?.name,
  );
  late final _addressController = TextEditingController(
    text: widget.property?.address,
  );

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      PropertyDraft(
        name: _nameController.text.trim(),
        address: _addressController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(
        widget.property == null ? 'Новый объект' : 'Изменить объект',
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Название',
                hintText: 'Например, Квартира',
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Введите название объекта';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _addressController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Адрес (необязательно)',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Сохранить')),
      ],
    );
  }
}
