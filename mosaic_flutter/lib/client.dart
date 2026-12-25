import 'package:mosaic_client/mosaic_client.dart';
import 'package:serverpod_flutter/serverpod_flutter.dart';

import 'config/app_config.dart';

/// Global Serverpod client & loaded config initialized before `runApp`.
late final AppConfig appConfig;
late final Client client;

Future<void> initializeClient() async {
  appConfig = await AppConfig.load();
  client = Client(appConfig.apiUrl)
    ..connectivityMonitor = FlutterConnectivityMonitor();
}
