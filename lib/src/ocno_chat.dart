import 'dart:async';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:ocno_connector/src/ocno_appearance.dart';
import 'package:ocno_connector/src/ocno_chat_page.dart';
import 'package:ocno_connector/src/ocno_chat_state.dart';
import 'package:ocno_connector/src/ocno_link_cache.dart';
import 'package:ocno_connector/src/ocno_notification_appearance.dart';
import 'package:ocno_connector/src/ocno_notifier.dart';
import 'package:ocno_connector/src/ocno_types.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// The okno space chat, as the app sees it.
///
/// [setup] once at start, then [open] when the customer asks for the chat:
///
/// ```dart
/// OcnoChat.setup(
///   linkProvider: () async => Uri.parse(await api.chatSessionUrl()),
///   navigatorKey: rootNavigatorKey,
/// );
/// await OcnoChat.open();
/// ```
///
/// Pushes go through [handlePush] in the foreground and
/// [handleBackgroundPush] in the app's background message handler.
abstract final class OcnoChat {
  /// The push data key the default [isChatPush] looks at.
  static const pushSourceKey = 'source';

  /// The value of [pushSourceKey] that marks a chat reply.
  static const pushSourceValue = 'ocno_chat';

  static GlobalKey<NavigatorState>? _navigatorKey;
  static OcnoAppearance _appearance = const OcnoAppearance();
  static OcnoNotificationAppearance _notification =
      const OcnoNotificationAppearance();
  static OcnoPushMatcher _pushMatcher = _isDefaultChatPush;
  static OcnoUnreadProvider? _unreadProvider;
  static AppLifecycleListener? _lifecycle;
  static Future<void> _notificationsReady = Future.value();
  static var _isOpening = false;

  /// Whether an agent replied since the customer last opened the chat.
  ///
  /// Kept on disk, so it survives a restart and picks up replies that came
  /// while the app was in the background. Set by [handlePush] and
  /// [handleBackgroundPush]; cleared when the chat opens, by [markRead] and
  /// by [logout].
  static ValueListenable<bool> get hasUnread => OcnoChatState.hasUnread;

  /// Whether the chat screen is on screen now.
  static ValueListenable<bool> get isOpen => OcnoChatState.isOpen;

  /// The look the chat screen opens with.
  static OcnoAppearance get appearance => _appearance;

  /// Remembers how to get a chat link, where to open the chat and how to
  /// draw its notifications.
  ///
  /// Call once, after `WidgetsFlutterBinding.ensureInitialized` and after the
  /// app's own `FlutterLocalNotificationsPlugin.initialize`, if it has one.
  ///
  /// - [navigatorKey] lets [open] work without a context, as from a
  ///   notification tap.
  /// - [notification] sets the channel, icon and title of reply
  ///   notifications.
  /// - [initializeNotifications]: the package initializes
  ///   `flutter_local_notifications` with a tap callback of its own. That
  ///   replaces a callback the app set before. Pass `false` when the app
  ///   initializes the plugin with its own callback, and forward taps to
  ///   [handleNotificationResponse].
  /// - [isChatPush] replaces the default check of `source: ocno_chat` in the
  ///   push data.
  /// - [unreadProvider] asks your backend for the unread state on setup and
  ///   on every resume; its answer overrides the local flag.
  /// - [linkTtl] is how long a chat link is reused. okno space links live 24
  ///   hours.
  /// - [onError] gets the errors the chat recovers from.
  static void setup({
    required OcnoLinkProvider linkProvider,
    GlobalKey<NavigatorState>? navigatorKey,
    OcnoAppearance appearance = const OcnoAppearance(),
    OcnoNotificationAppearance notification =
        const OcnoNotificationAppearance(),
    bool initializeNotifications = true,
    OcnoPushMatcher? isChatPush,
    OcnoUnreadProvider? unreadProvider,
    Duration linkTtl = const Duration(hours: 23),
    OcnoErrorHandler? onError,
  }) {
    WidgetsFlutterBinding.ensureInitialized();
    _navigatorKey = navigatorKey;
    _appearance = appearance;
    _notification = notification;
    _pushMatcher = isChatPush ?? _isDefaultChatPush;
    _unreadProvider = unreadProvider;
    OcnoChatState.onError = onError;
    OcnoChatState.linkCache = OcnoLinkCache(
      provider: linkProvider,
      ttl: linkTtl,
    );
    _lifecycle ??= AppLifecycleListener(
      onResume: () => unawaited(refreshUnread()),
    );
    OcnoChatState.notificationsInitialized = true;
    if (initializeNotifications) {
      _notificationsReady = OcnoChatState.guard(
        () => OcnoChatState.notifier.initialize(
          defaultIcon: notification.androidDefaultIcon,
          onTap: handleNotificationResponse,
        ),
      );
    }
    unawaited(refreshUnread());
  }

  /// Replaces the look of the chat screen from its next opening.
  static void setAppearance(OcnoAppearance appearance) =>
      _appearance = appearance;

  /// Pushes the chat screen and completes when the customer leaves it.
  ///
  /// Uses [context]'s navigator, or the `navigatorKey` given to [setup].
  /// Does nothing while the chat is open or opening, so a double tap opens
  /// it once.
  static Future<void> open({BuildContext? context}) async {
    if (_isOpening || OcnoChatState.isOpen.value) return;
    OcnoChatState.requireLinkCache();
    final navigator = context != null
        ? Navigator.of(context)
        : _requireNavigatorKey().currentState;
    if (navigator == null) {
      throw StateError(
        'The navigatorKey given to OcnoChat.setup is not attached to a '
        'Navigator yet.',
      );
    }
    _isOpening = true;
    try {
      await navigator.push(
        MaterialPageRoute<void>(builder: (_) => const OcnoChatPage()),
      );
    } finally {
      _isOpening = false;
    }
  }

  /// Fetches a chat link ahead of time, so the first [open] does not wait
  /// for your backend. Call after login.
  static Future<void> prefetchLink() =>
      OcnoChatState.guard(() => OcnoChatState.requireLinkCache().get());

  /// Whether a push's data is a chat reply.
  static bool isChatPush(Map<String, dynamic> data) => _pushMatcher(data);

  /// Handles a push that came while the app is in the foreground.
  ///
  /// Answers whether the push was the chat's, so the app can skip its own
  /// handling of it. While the chat is open it does nothing more: the reply
  /// is already on screen. Otherwise it sets [hasUnread] and, on Android,
  /// draws the notification. On iOS it draws only with
  /// [OcnoNotificationAppearance.showInForegroundOnIOS].
  static Future<bool> handlePush(Map<String, dynamic> data) async {
    if (!isChatPush(data)) return false;
    if (OcnoChatState.isOpen.value) return true;
    OcnoChatState.setUnread(true);
    if (_drawsInForeground) {
      await _notificationsReady;
      await OcnoChatState.guard(
        () => OcnoChatState.notifier.show(data, _notification),
      );
    }
    return true;
  }

  /// Handles a push in the app's background message handler, which runs in
  /// an isolate of its own where [setup] was never called.
  ///
  /// Saves the unread flag to disk for the app to pick up on resume and, on
  /// Android, draws the notification. Pass the same [notification] and
  /// [isChatPush] as to [setup]. Answers whether the push was the chat's.
  ///
  /// ```dart
  /// @pragma('vm:entry-point')
  /// Future<void> onBackgroundMessage(RemoteMessage message) async {
  ///   if (await OcnoChat.handleBackgroundPush(message.data)) return;
  ///   // the app's own pushes
  /// }
  /// ```
  static Future<bool> handleBackgroundPush(
    Map<String, dynamic> data, {
    OcnoNotificationAppearance notification =
        const OcnoNotificationAppearance(),
    OcnoPushMatcher? isChatPush,
  }) async {
    if (!(isChatPush ?? _isDefaultChatPush)(data)) return false;
    await OcnoChatState.store.write(true);
    if (defaultTargetPlatform == TargetPlatform.android) {
      final notifier = OcnoChatState.notifier;
      if (!OcnoChatState.notificationsInitialized) {
        await notifier.initialize(defaultIcon: notification.androidDefaultIcon);
        OcnoChatState.notificationsInitialized = true;
      }
      await notifier.show(data, notification);
    }
    return true;
  }

  /// Opens the chat if [response] is a tap on a notification the package
  /// drew, and answers whether it was.
  ///
  /// The package sets this as the tap callback itself. Call it from the
  /// app's own callback when [setup] got `initializeNotifications: false`.
  static bool handleNotificationResponse(NotificationResponse response) {
    if (!OcnoNotificationPayload.matches(response)) return false;
    unawaited(_openSafely());
    return true;
  }

  /// Opens the chat if the app was launched by a tap on a chat notification
  /// the package drew, and answers whether it was.
  ///
  /// Call once at start, after the navigator is built.
  static Future<bool> openIfLaunchedFromChat() async {
    await _notificationsReady;
    var launched = false;
    await OcnoChatState.guard(() async {
      launched = await OcnoChatState.notifier.launchedFromChat();
    });
    if (launched) unawaited(_openSafely());
    return launched;
  }

  /// Opens the chat if [data] is a chat push the system drew and the
  /// customer tapped, and answers whether it was.
  ///
  /// For iOS, where the system draws the APNs alert: pass the data of
  /// `FirebaseMessaging.onMessageOpenedApp` and `getInitialMessage`.
  static bool handleOpenedPush(Map<String, dynamic> data) {
    if (!isChatPush(data)) return false;
    unawaited(_openSafely());
    return true;
  }

  /// Reads the unread flag again: from disk, where a background push wrote
  /// it, and from the `unreadProvider` given to [setup].
  ///
  /// Runs on setup and on every resume by itself.
  static Future<void> refreshUnread() => OcnoChatState.guard(() async {
    var unread = await OcnoChatState.store.read();
    final provider = _unreadProvider;
    if (provider != null) unread = await provider();
    if (OcnoChatState.isOpen.value) unread = false;
    if (unread != OcnoChatState.hasUnread.value) {
      OcnoChatState.setUnread(unread);
    }
  });

  /// Clears [hasUnread], on screen and on disk.
  static void markRead() => OcnoChatState.setUnread(false);

  /// Forgets the customer: clears [hasUnread], the cached chat link and the
  /// chat notification. Call on logout.
  ///
  /// With [clearWebViewData], the default, it also clears the cookies and
  /// local storage of **every** WebView in the app, since neither platform
  /// can clear them for one site. Without it, the next customer on the
  /// device may open the previous one's chat until the cached link expires.
  static Future<void> logout({bool clearWebViewData = true}) async {
    OcnoChatState.hasUnread.value = false;
    OcnoChatState.linkCache?.clear();
    await OcnoChatState.guard(() => OcnoChatState.store.write(false));
    await OcnoChatState.guard(OcnoChatState.notifier.cancel);
    if (clearWebViewData) {
      await OcnoChatState.guard(WebViewCookieManager().clearCookies);
      await OcnoChatState.guard(WebViewController().clearLocalStorage);
    }
  }

  static bool get _drawsInForeground => switch (defaultTargetPlatform) {
    TargetPlatform.android => true,
    TargetPlatform.iOS => _notification.showInForegroundOnIOS,
    _ => false,
  };

  static Future<void> _openSafely() => OcnoChatState.guard(open);

  static bool _isDefaultChatPush(Map<String, dynamic> data) =>
      data[pushSourceKey] == pushSourceValue;

  static GlobalKey<NavigatorState> _requireNavigatorKey() =>
      _navigatorKey ??
      (throw StateError(
        'Pass a context to OcnoChat.open or a navigatorKey to OcnoChat.setup.',
      ));

  /// Drops everything [setup] remembered; for tests.
  @visibleForTesting
  static void reset() {
    _navigatorKey = null;
    _appearance = const OcnoAppearance();
    _notification = const OcnoNotificationAppearance();
    _pushMatcher = _isDefaultChatPush;
    _unreadProvider = null;
    _lifecycle?.dispose();
    _lifecycle = null;
    _notificationsReady = Future.value();
    _isOpening = false;
    OcnoChatState.reset();
  }
}
