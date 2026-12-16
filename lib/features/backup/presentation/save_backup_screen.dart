import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/utils/device_files.dart';
import '../../../shared/widgets/info_card.dart';
import '../data/backup_repository.dart';
import '../domain/backup_file.dart';
import 'password_field.dart';

/// Придумать пароль и сохранить зашифрованную копию в файл.
class SaveBackupScreen extends StatefulWidget {
  const SaveBackupScreen({super.key});

  @override
  State<SaveBackupScreen> createState() => _SaveBackupScreenState();
}

class _SaveBackupScreenState extends State<SaveBackupScreen> {
  static const _minPasswordLength = 8;

  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _repeated = TextEditingController();
  bool _isBusy = false;

  @override
  void dispose() {
    _password.dispose();
    _repeated.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isBusy || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _isBusy = true);
    final messenger = ScaffoldMessenger.of(context);
    var isSaved = false;
    String? message;
    try {
      final backup = await BackupRepository().read();
      final file = await _encrypt(backup.encode(), _password.text);
      final date = backup.createdAt.toIso8601String().substring(0, 10);
      isSaved = await const DeviceFiles().saveBackup('OnoY-$date.onoy', file);
      if (isSaved) message = 'Копия сохранена. Не забудьте пароль.';
    } catch (error) {
      message = 'Не удалось сохранить копию: $error';
    }
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (message != null) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
    // Если поверх лёг экран блокировки, закрывать нужно не его.
    if (isSaved && ModalRoute.of(context)!.isCurrent) {
      Navigator.of(context).pop();
    }
  }

  // Отдельная функция, чтобы в изолят не попал сам экран.
  static Future<Uint8List> _encrypt(String content, String password) =>
      Isolate.run(() => encryptBackup(content, password));

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    return Scaffold(
      appBar: AppBar(title: const Text('Сохранить копию')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const InfoCard(
                  icon: Icons.shield_outlined,
                  title: 'Что попадёт в файл',
                  message: 'Дома, лицевые счета, начисления, показания, карты '
                      'и кошельки с полными номерами, настройки. PIN-код '
                      'не сохраняется.\n\nФайл зашифрован вашим паролем. '
                      'Забытый пароль восстановить нельзя, и копия '
                      'не откроется.',
                ),
                const SizedBox(height: 20),
                PasswordField(
                  controller: _password,
                  label: 'Пароль для копии',
                  helperText: 'Не короче $_minPasswordLength символов. Лучше '
                      'всего несколько случайных слов.',
                  enabled: !_isBusy,
                  textInputAction: TextInputAction.next,
                  validator: (value) =>
                      (value ?? '').length < _minPasswordLength
                          ? 'Нужно не меньше $_minPasswordLength символов'
                          : null,
                ),
                gap,
                PasswordField(
                  controller: _repeated,
                  label: 'Повторите пароль',
                  enabled: !_isBusy,
                  validator: (value) =>
                      value == _password.text ? null : 'Пароли не совпадают',
                  onSubmitted: _save,
                ),
                const SizedBox(height: 28),
                FilledButton(
                  onPressed: _isBusy ? null : _save,
                  child:
                      Text(_isBusy ? 'Подождите…' : 'Выбрать, куда сохранить'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
