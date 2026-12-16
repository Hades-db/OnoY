import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/utils/device_files.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/info_card.dart';
import '../data/backup_repository.dart';
import '../domain/backup_data.dart';
import '../domain/backup_file.dart';
import 'password_field.dart';

/// Выбрать файл копии, ввести пароль и заменить данные на телефоне.
class RestoreBackupScreen extends StatefulWidget {
  const RestoreBackupScreen({super.key, required this.onRestored});

  final VoidCallback onRestored;

  @override
  State<RestoreBackupScreen> createState() => _RestoreBackupScreenState();
}

class _RestoreBackupScreenState extends State<RestoreBackupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  Uint8List? _file;
  bool _isBusy = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<String?> Function() action) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    String? message;
    try {
      message = await action();
    } on BackupException catch (error) {
      message = error.message;
    } catch (error) {
      message = 'Не получилось: $error';
    }
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (message == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<String?> _pick() async {
    final file = await const DeviceFiles().open();
    if (file == null || !mounted) return null;
    checkBackupFile(file);
    _password.clear();
    setState(() => _file = file);
    return null;
  }

  Future<String?> _restore() async {
    FocusScope.of(context).unfocus();
    final backup = await _decrypt(_file!, _password.text);
    if (!mounted || !await _confirm(backup)) return null;
    await BackupRepository().restore(backup);
    widget.onRestored();
    if (mounted && ModalRoute.of(context)!.isCurrent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Данные восстановлены')),
      );
      Navigator.of(context).pop();
      return null;
    }
    return 'Данные восстановлены';
  }

  // Отдельная функция, чтобы в изолят не попал сам экран.
  static Future<BackupData> _decrypt(Uint8List file, String password) =>
      Isolate.run(() => BackupData.decode(decryptBackup(file, password)));

  Future<bool> _confirm(BackupData backup) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Заменить данные?'),
        content: Text(
          'Копия от ${formatDate(backup.createdAt)}. '
          'Объектов: ${backup.count('properties')}, '
          'начислений: ${backup.count('bills')}, '
          'карт и кошельков: ${backup.count('money_accounts')}.\n\n'
          'Всё, что сейчас есть в приложении, удалится без возможности '
          'вернуть. PIN-код останется прежним.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Заменить'),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  void _submit() {
    if (_formKey.currentState!.validate()) _run(_restore);
  }

  @override
  Widget build(BuildContext context) {
    final hasFile = _file != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Восстановить из копии')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InfoCard(
                  icon: hasFile
                      ? Icons.check_circle_outline
                      : Icons.settings_backup_restore,
                  title: hasFile ? 'Файл выбран' : 'Выберите файл копии',
                  message: hasFile
                      ? 'Введите пароль, который придумали при сохранении. '
                          'Перед заменой данных приложение спросит ещё раз.'
                      : 'Его имя заканчивается на .onoy. Данные из копии '
                          'заменят всё, что сейчас есть в приложении.',
                ),
                const SizedBox(height: 20),
                if (hasFile) ...[
                  PasswordField(
                    controller: _password,
                    label: 'Пароль от копии',
                    enabled: !_isBusy,
                    validator: (value) =>
                        (value ?? '').isEmpty ? 'Введите пароль' : null,
                    onSubmitted: _submit,
                  ),
                  const SizedBox(height: 28),
                  FilledButton(
                    onPressed: _isBusy ? null : _submit,
                    child: Text(_isBusy ? 'Подождите…' : 'Восстановить'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _isBusy ? null : () => _run(_pick),
                    child: const Text('Выбрать другой файл'),
                  ),
                ] else
                  FilledButton(
                    onPressed: _isBusy ? null : () => _run(_pick),
                    child: const Text('Выбрать файл'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
