import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/theme/app_colors.dart';
import 'features/accounts/presentation/accounts_controller.dart';
import 'features/accounts/presentation/accounts_screen.dart';
import 'features/home_hub/presentation/home_hub_screen.dart';
import 'features/lock/presentation/lock_controller.dart';
import 'features/lock/presentation/lock_screen.dart';
import 'features/lock/presentation/pin_flow_screen.dart';
import 'features/profile/presentation/profile_screen.dart';
import 'shared/widgets/inline_error.dart';

class OnoYApp extends StatefulWidget {
  const OnoYApp({super.key});

  @override
  State<OnoYApp> createState() => _OnoYAppState();
}

class _OnoYAppState extends State<OnoYApp> with WidgetsBindingObserver {
  final _lock = LockController();

  var _navigatorKey = GlobalKey<NavigatorState>();
  int _resetCount = 0;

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
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lock.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        _lock.onBackground();
      case AppLifecycleState.resumed:
        _lock.onForeground();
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
    if (_wasOpened) return _MainNavigation(lock: _lock);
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
    return MaterialApp(
      key: ValueKey(_resetCount),
      navigatorKey: _navigatorKey,
      title: 'OnoY',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          surface: AppColors.surface,
        ),
        scaffoldBackgroundColor: AppColors.background,
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.textPrimary,
          centerTitle: false,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: AppColors.surface,
          indicatorColor: AppColors.primary.withValues(alpha: 0.12),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final isSelected = states.contains(WidgetState.selected);
            return TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              color: isSelected ? AppColors.primary : AppColors.textSecondary,
            );
          }),
        ),
      ),
      home: _buildHome(),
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
  const _MainNavigation({required this.lock});

  final LockController lock;

  @override
  State<_MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<_MainNavigation> {
  static const _accountsTab = 2;

  final _accounts = AccountsController()..load();
  int _selectedIndex = 1;

  late final _screens = [
    ProfileScreen(lock: widget.lock),
    HomeHubScreen(
      accounts: _accounts,
      onOpenAccounts: () => setState(() => _selectedIndex = _accountsTab),
    ),
    AccountsScreen(controller: _accounts),
  ];

  @override
  void dispose() {
    _accounts.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
