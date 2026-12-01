import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'api/api_services.dart';
import 'core/theme.dart';
import 'providers/auth_provider.dart';
import 'screens/auth/auth_gate.dart';

class MealManagerApp extends StatelessWidget {
  const MealManagerApp({super.key, required this.services});

  final ApiServices services;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ApiServices>.value(value: services),
        ChangeNotifierProvider(create: (_) => AuthProvider(services)),
      ],
      child: MaterialApp(
        title: 'Cantine',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        locale: const Locale('fr', 'FR'),
        supportedLocales: const [Locale('fr', 'FR'), Locale('fr')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const AuthGate(),
      ),
    );
  }
}
