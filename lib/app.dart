import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'features/accounts/presentation/accounts_controller.dart';
import 'features/accounts/presentation/accounts_screen.dart';
import 'features/home_hub/data/property_repository.dart';
import 'features/home_hub/presentation/home_hub_screen.dart';
import 'features/lock/presentation/lock_controller.dart';
import 'features/lock/presentation/lock_screen.dart';
import 'features/lock/presentation/pin_flow_screen.dart';
import 'features/profile/presentation/profile_screen.dart';
import 'features/qr_scanner/domain/payment_qr.dart';
import 'features/qr_scanner/presentation/qr_result_screen.dart';
import 'features/qr_scanner/presentation/qr_scanner_screen.dart';
import 'features/reminders/presentation/reminder_controller.dart';
import 'shared/widgets/inline_error.dart';
import 'shared/widgets/onoy_logo.dart';

class OnoYApp extends StatefulWidget {
  const OnoYApp({super.key, required this.theme});

  final ThemeController theme;

  @override
  State<OnoYApp> createState() => _OnoYAppState();
}

class _OnoYAppState extends State<OnoYApp> with WidgetsBindingObserver {
  final _lock = LockController();
  final _reminders = ReminderController();

  var _navigatorKey = GlobalKey<NavigatorState>();
  int _resetCount = 0;

  /// Растёт после восстановления копии, чтобы экраны прочитали данные заново.
  int _dataVersion = 0;

  /// До первого входа экраны с данными не строятся вообще.
  bool _wasOpened = false;

  /// Экран блокировки поверх открытых экранов, чтобы не терять их состояние.
  Route<void>? _lockRoute;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lock
      ..addListener(_onLockChanged)
      ..load();
    _reminders.sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lock.dispose();
    _reminders.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        _lock.onBackground();
        _reminders.sync();
      case AppLifecycleState.resumed:
        _lock.onForeground();
        // В настройках телефона могли разрешить или запретить уведомления.
        _reminders.sync();
      // inactive приходит и от окна биометрии, это не уход из приложения.
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }

  void _onLockChanged() {
    setState(() {
      if (_lock.resetCount != _resetCount) {
        _resetCount = _lock.resetCount;
        _navigatorKey = GlobalKey<NavigatorState>();
        _lockRoute = null;
        _wasOpened = false;
        // Вместе с базой стёрлись тема и напоминания.
        widget.theme.load();
        _reminders.sync();
      }
      if (_lock.stage == LockStage.open) _wasOpened = true;
    });
    final navigator = _navigatorKey.currentState;
    final lockRoute = _lockRoute;
    if (navigator == null || !_wasOpened) return;
    if (_lock.stage == LockStage.locked && lockRoute == null) {
      _showLock(navigator);
    } else if (_lock.stage == LockStage.open && lockRoute != null) {
      _lockRoute = null;
      navigator
        ..popUntil((route) => identical(route, lockRoute))
        ..pop();
    }
  }

  void _onRestored() {
    setState(() => _dataVersion++);
    // Тема и напоминания тоже пришли из копии.
    widget.theme.load();
    _reminders.sync();
  }

  Future<void> _showLock(NavigatorState navigator) async {
    final route = PageRouteBuilder<void>(
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, __, ___) => LockScreen(controller: _lock),
    );
    _lockRoute = route;
    await navigator.push(route);
    // Экран под блокировкой мог закрыть её своим pop() — возвращаем на место.
    if (mounted && identical(_lockRoute, route)) _showLock(navigator);
  }

  Widget _buildHome() {
    if (_wasOpened) {
      return _MainNavigation(
        key: ValueKey(_dataVersion),
        lock: _lock,
        theme: widget.theme,
        reminders: _reminders,
        onRestored: _onRestored,
      );
    }
    return switch (_lock.stage) {
      LockStage.loading || LockStage.open => const Scaffold(),
      LockStage.failed => _LockFailedScreen(controller: _lock),
      LockStage.offerSetup => PinFlowScreen(
          controller: _lock,
          flow: PinFlow.welcome,
        ),
      LockStage.locked => LockScreen(controller: _lock),
    };
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: widget.theme,
      builder: (context, themeMode, _) => MaterialApp(
        key: ValueKey(_resetCount),
        navigatorKey: _navigatorKey,
        title: 'OnoY',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: lightTheme,
        darkTheme: darkTheme,
        themeMode: themeMode,
        // Значки строки состояния на экранах без шапки, например при вводе PIN.
        builder: (context, child) => AnnotatedRegion(
          value: Theme.of(context).brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: child!,
        ),
        home: _buildHome(),
      ),
    );
  }
}

/// Настройки входа не прочитались: данные не показываем, даём повторить.
class _LockFailedScreen extends StatelessWidget {
  const _LockFailedScreen({required this.controller});

  final LockController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                InlineError(
                  message: 'Не удалось прочитать настройки входа. '
                      'Попробуйте ещё раз или перезапустите телефон.',
                  onRetry: controller.load,
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => confirmErase(context, controller),
                  child: const Text('Стереть данные и начать заново'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MainNavigation extends StatefulWidget {
  const _MainNavigation({
    super.key,
    required this.lock,
    required this.theme,
    required this.reminders,
    required this.onRestored,
  });

  final LockController lock;
  final ThemeController theme;
  final ReminderController reminders;
  final VoidCallback onRestored;

  @override
  State<_MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<_MainNavigation> {
  static const _homeTab = 1;
  static const _accountsTab = 2;

  final _accounts = AccountsController()..load();
  final _billsChanged = ValueNotifier(0);
  int _selectedIndex = _homeTab;

  late final _screens = [
    ProfileScreen(
      lock: widget.lock,
      theme: widget.theme,
      reminders: widget.reminders,
      onRestored: widget.onRestored,
    ),
    HomeHubScreen(
      accounts: _accounts,
      onOpenAccounts: () => setState(() => _selectedIndex = _accountsTab),
      billsChanged: _billsChanged,
    ),
    AccountsScreen(controller: _accounts),
  ];

  @override
  void dispose() {
    _accounts.dispose();
    _billsChanged.dispose();
    super.dispose();
  }

  Future<void> _scanReceipt() async {
    final navigator = Navigator.of(context);
    final raw = await navigator.push(
      MaterialPageRoute<String>(builder: (_) => const QrScannerScreen()),
    );
    if (raw == null) return;
    var message = 'Начисление добавлено';
    try {
      final accounts = await PropertyRepository().getAllUtilityAccounts();
      if (!mounted) return;
      final added = await navigator.push(
        MaterialPageRoute<bool>(
          builder: (_) =>
              QrResultScreen(qr: PaymentQr.parse(raw), accounts: accounts),
        ),
      );
      if (added != true || !mounted) return;
      _billsChanged.value++;
      setState(() => _selectedIndex = _homeTab);
    } catch (error) {
      message = 'Не удалось загрузить данные: $error';
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const OnoYLogo(),
            const SizedBox(width: 8),
            Text(
              'OnoY',
              style: TextStyle(
                color: context.colors.primary,
                fontSize: 21,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.tonalIcon(
              onPressed: _scanReceipt,
              icon: const Icon(Icons.qr_code_scanner, size: 18),
              label: const Text('Сканер QR'),
            ),
          ),
        ],
      ),
      body: IndexedStack(index: _selectedIndex, children: _screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Профиль',
          ),
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Мой дом',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Счета',
          ),
        ],
      ),
    );
  }
}
