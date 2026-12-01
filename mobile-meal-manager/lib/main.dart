import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'api/api_services.dart';
import 'app.dart';
import 'core/api_client.dart';
import 'core/constants.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr_FR');

  final services = ApiServices(ApiClient(baseUrl: resolveApiBaseUrl()));

  runApp(MealManagerApp(services: services));
}
