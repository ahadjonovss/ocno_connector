import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:okno_connector/src/okno_notification_appearance.dart';

abstract interface class OknoNotifier {
  Future<void> initialize({
    required String defaultIcon,
    void Function(NotificationResponse response)? onTap,
  });

  Future<void> show(
    Map<String, dynamic> data,
    OknoNotificationAppearance appearance,
  );

  Future<void> cancel();

  Future<bool> launchedFromChat();
}

abstract final class OknoNotificationPayload {
  static const value = 'okno_chat';

  static bool matches(NotificationResponse response) =>
      response.payload == value;
}

class FlutterOknoNotifier implements OknoNotifier {
  static const _id = 0x6F6B6E6F;

  final _plugin = FlutterLocalNotificationsPlugin();

  @override
  Future<void> initialize({
    required String defaultIcon,
    void Function(NotificationResponse response)? onTap,
  }) async {
    await _plugin.initialize(
      settings: InitializationSettings(
        android: AndroidInitializationSettings(defaultIcon),
        iOS: const DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: onTap,
    );
  }

  @override
  Future<void> show(
    Map<String, dynamic> data,
    OknoNotificationAppearance appearance,
  ) => _plugin.show(
    id: _id,
    title: appearance.title ?? data['title']?.toString(),
    body: data['body']?.toString(),
    payload: OknoNotificationPayload.value,
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        appearance.channelId,
        appearance.channelName,
        channelDescription: appearance.channelDescription,
        icon: appearance.icon,
        color: appearance.color,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBanner: true,
        presentList: true,
        presentSound: true,
      ),
    ),
  );

  @override
  Future<void> cancel() => _plugin.cancel(id: _id);

  @override
  Future<bool> launchedFromChat() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    final response = details?.notificationResponse;
    return (details?.didNotificationLaunchApp ?? false) &&
        response != null &&
        OknoNotificationPayload.matches(response);
  }
}
