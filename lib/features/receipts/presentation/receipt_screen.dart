import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/models/bill.dart';
import '../../../shared/widgets/inline_error.dart';
import '../domain/receipt_pdf.dart';

/// Просмотр квитанции, сохранение файла на телефон и отправка.
class ReceiptScreen extends StatefulWidget {
  const ReceiptScreen({super.key, required this.bill});

  final Bill bill;

  static Future<void> open(BuildContext context, Bill bill) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => ReceiptScreen(bill: bill)),
      );

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  static const _files = MethodChannel('kg.onoy/files');

  Uint8List? _pdf;
  String? _error;
  bool _isBusy = false;

  String get _fileName => receiptFileName(widget.bill);

  @override
  void initState() {
    super.initState();
    _build();
  }

  Future<void> _build() async {
    try {
      final pdf = await buildReceiptPdf(
        widget.bill,
        regularFont: await rootBundle.load('assets/fonts/Roboto-Regular.ttf'),
        boldFont: await rootBundle.load('assets/fonts/Roboto-Bold.ttf'),
      );
      if (!mounted) return;
      setState(() {
        _pdf = pdf;
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _run(Future<String?> Function() action) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    String? message;
    try {
      message = await action();
    } catch (error) {
      message = 'Не получилось: $error';
    }
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (message == null) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<String?> _save(Uint8List pdf) async {
    final saved = await _files.invokeMethod<bool>(
      'savePdf',
      {'name': _fileName, 'bytes': pdf},
    );
    // false — пользователь сам закрыл окно выбора папки.
    return saved == true ? 'Квитанция сохранена' : null;
  }

  Future<String?> _share(Uint8List pdf) async {
    await Printing.sharePdf(bytes: pdf, filename: _fileName);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final pdf = _pdf;
    final error = _error;
    return Scaffold(
      appBar: AppBar(title: const Text('Квитанция')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: error != null
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: InlineError(
                          message: 'Не удалось составить квитанцию: $error',
                          onRetry: _build,
                        ),
                      ),
                    )
                  : pdf == null
                      ? const Center(child: CircularProgressIndicator())
                      : PdfPreview(
                          build: (_) => pdf,
                          useActions: false,
                          scrollViewDecoration: BoxDecoration(
                            color: context.colors.background,
                          ),
                        ),
            ),
            if (pdf != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed:
                            _isBusy ? null : () => _run(() => _save(pdf)),
                        icon: const Icon(Icons.download),
                        label: const Text('Скачать'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed:
                            _isBusy ? null : () => _run(() => _share(pdf)),
                        icon: const Icon(Icons.share_outlined),
                        label: const Text('Отправить'),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
