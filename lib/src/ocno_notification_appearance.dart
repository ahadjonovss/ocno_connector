import 'package:flutter/widgets.dart';

/// How the package draws a chat reply as a notification.
///
/// On Android the package draws every reply that arrives as a data-only push.
/// On iOS the system draws the APNs alert in the background; in the
/// foreground the package draws only with [showInForegroundOnIOS].
class OcnoNotificationAppearance {
  /// Creates the notification settings; the defaults use a channel of the
  /// package's own and the app's launcher icon.
  const OcnoNotificationAppearance({
    this.title,
    this.channelId = 'ocno_chat',
    this.channelName = 'Support chat',
    this.channelDescription,
    this.icon,
    this.color,
    this.showInForegroundOnIOS = false,
  });

  /// The title of every reply; the push's own `title` when `null`.
  final String? title;

  /// The Android channel to post in. Pass the app's existing channel to keep
  /// one channel in the system settings.
  final String channelId;

  /// The channel's name in the system settings, used when the package
  /// creates the channel.
  final String channelName;

  /// The channel's description in the system settings.
  final String? channelDescription;

  /// The Android drawable for the small icon, such as `ic_notification`;
  /// the launcher icon when `null`.
  final String? icon;

  /// The Android accent colour of the notification.
  final Color? color;

  /// Whether to draw a reply on iOS while the app is in the foreground.
  ///
  /// Off by default: drawing needs `flutter_local_notifications` to be the
  /// `UNUserNotificationCenter` delegate, which `firebase_messaging` also
  /// wants to be.
  final bool showInForegroundOnIOS;

  /// The icon the package initializes `flutter_local_notifications` with.
  String get androidDefaultIcon => icon ?? '@mipmap/ic_launcher';
}
