import 'package:serverpod/serverpod.dart';

import '../../room/room_utils.dart';

class AppConfigWidget extends JsonWidget {
  final String apiUrl;
  final String joinBaseUrl;

  AppConfigWidget({
    required this.apiUrl,
    required this.joinBaseUrl,
  }) : super(
         object: {
           'apiUrl': apiUrl,
           'joinBaseUrl': joinBaseUrl,
         },
       );
}

class AppConfigRoute extends WidgetRoute {
  AppConfigWidget widget;

  AppConfigRoute({
    required final ServerConfig apiConfig,
    required final ServerConfig? webConfig,
  }) : widget = AppConfigWidget(
         apiUrl: apiConfig.apiUrl.toString(),
         joinBaseUrl: RoomUtils.resolveJoinBaseUrl(webConfig),
       );

  @override
  Future<WebWidget> build(Session session, Request request) async {
    return widget;
  }
}

extension on ServerConfig {
  Uri get apiUrl => Uri(
    scheme: publicScheme,
    host: publicHost,
    port: publicPort,
  );
}
