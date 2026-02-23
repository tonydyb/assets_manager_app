import 'package:flutter/material.dart';

import 'routes.dart';
import 'screens/dashboard_page.dart';

class AssetsManagerApp extends StatelessWidget {
  const AssetsManagerApp({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1E3A8A)),
      useMaterial3: true,
    );

    return MaterialApp(
      title: 'Assets Manager',
      theme: theme,
      initialRoute: AppRoutes.dashboard,
      routes: AppRoutes.map,
    );
  }
}
