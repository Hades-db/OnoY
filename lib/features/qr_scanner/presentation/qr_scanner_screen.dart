import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Камера с рамкой. Закрывается с текстом первого распознанного QR-кода.
class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  static const _settings = MethodChannel('kg.onoy/settings');

  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  late final AppLifecycleListener _lifecycle;
  bool _isDone = false;

  /// Только после перехода в настройки: иначе отказ сразу вызывал бы
  /// повторный запрос разрешения.
  bool _isInSettings = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (!_isInSettings) return;
        _isInSettings = false;
        _controller.start();
      },
    );
  }

  void _openSettings() {
    _isInSettings = true;
    _settings.invokeMethod<void>('openAppSettings');
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    // isCurrent: код мог попасть в камеру, пока сверху экран блокировки.
    if (_isDone || !mounted || !ModalRoute.of(context)!.isCurrent) return;
    for (final barcode in capture.barcodes) {
      final text = barcode.rawValue;
      if (text == null || text.isEmpty) continue;
      _isDone = true;
      HapticFeedback.mediumImpact();
      Navigator.of(context).pop(text);
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Сканер квитанций'),
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        actions: [
          ValueListenableBuilder(
            valueListenable: _controller,
            builder: (context, state, _) {
              final isOn = state.torchState == TorchState.on;
              if (state.torchState == TorchState.unavailable) {
                return const SizedBox.shrink();
              }
              return IconButton(
                onPressed: _controller.toggleTorch,
                tooltip: isOn ? 'Выключить фонарик' : 'Включить фонарик',
                icon: Icon(isOn ? Icons.flash_on : Icons.flash_off),
              );
            },
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          final side = min(size.width, size.height) * 0.72;
          final window = Rect.fromCenter(
            center: size.center(Offset.zero),
            width: side,
            height: side,
          );
          return Stack(
            fit: StackFit.expand,
            children: [
              MobileScanner(
                controller: _controller,
                scanWindow: window,
                onDetect: _onDetect,
                errorBuilder: (context, error) => _CameraError(
                  isDenied: error.errorCode ==
                      MobileScannerErrorCode.permissionDenied,
                  onRetry: _controller.start,
                  onOpenSettings: _openSettings,
                ),
                overlayBuilder: (context, _) => Stack(
                  children: [
                    ScanWindowOverlay(
                      controller: _controller,
                      scanWindow: window,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    Positioned(
                      top: window.bottom + 24,
                      left: 32,
                      right: 32,
                      child: const Text(
                        'Наведите рамку на QR-код квитанции',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontSize: 16),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError({
    required this.isDenied,
    required this.onRetry,
    required this.onOpenSettings,
  });

  final bool isDenied;
  final VoidCallback onRetry;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.no_photography_outlined,
                color: Colors.white,
                size: 48,
              ),
              const SizedBox(height: 16),
              Text(
                isDenied
                    ? 'Чтобы сканировать квитанции, разрешите OnoY доступ '
                        'к камере в настройках телефона.'
                    : 'Не удалось включить камеру.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, height: 1.5),
              ),
              const SizedBox(height: 20),
              if (isDenied)
                FilledButton(
                  onPressed: onOpenSettings,
                  child: const Text('Открыть настройки'),
                ),
              TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                child: const Text('Попробовать ещё раз'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
