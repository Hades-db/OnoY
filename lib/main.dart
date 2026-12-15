import 'package:flutter/material.dart';

import 'app.dart';
import 'core/theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // До первого кадра, чтобы приложение не мигнуло чужой темой.
  final theme = ThemeController();
  await theme.load();
  runApp(OnoYApp(theme: theme));
}
