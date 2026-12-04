import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:ocno_connector/ocno_connector.dart';
import 'package:ocno_connector/src/ocno_notifier.dart';

class FakeNotifier implements OcnoNotifier {
  final shown = <Map<String, dynamic>>[];
  final appearances = <OcnoNotificationAppearance>[];
  var initializeCount = 0;
  var cancelCount = 0;
  var launched = false;
  void Function(NotificationResponse response)? onTap;

  @override
  Future<void> initialize({
    required String defaultIcon,
    void Function(NotificationResponse response)? onTap,
  }) async {
    initializeCount++;
    this.onTap = onTap;
  }

  @override
  Future<void> show(
    Map<String, dynamic> data,
    OcnoNotificationAppearance appearance,
  ) async {
    shown.add(data);
    appearances.add(appearance);
  }

  @override
  Future<void> cancel() async => cancelCount++;

  @override
  Future<bool> launchedFromChat() async => launched;
}

NotificationResponse tapWithPayload(String? payload) => NotificationResponse(
  notificationResponseType: NotificationResponseType.selectedNotification,
  payload: payload,
);
