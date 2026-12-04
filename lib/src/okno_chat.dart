import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:okno_connector/src/okno_appearance.dart';
import 'package:okno_connector/src/okno_chat_page.dart';
import 'package:okno_connector/src/okno_chat_state.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Returns a fresh chat link for the signed-in customer.
///
/// Calls your backend, which calls okno space's
/// `POST /api/v1/app-chat/sessions` with the API key and hands back its `url`.
/// Never call okno space from the app itself.
typedef OknoLinkProvider = Future<Uri> Function();

/// Tells whether a push's data is a chat reply.
typedef OknoPushMatcher = bool Function(Map<String, dynamic> data);

/// Gets an error the chat recovered from, for crash reporting.
typedef OknoErrorHandler = void Function(Object error, StackTrace stackTrace);

/// The okno space chat, as the app sees it.
///
/// [setup] once at start, then [open] when the customer asks for the chat:
///
/// ```dart
/// OknoChat.setup(
///   linkProvider: () async => Uri.parse(await api.chatSessionUrl()),
///   navigatorKey: rootNavigatorKey,
/// );
/// await OknoChat.open();
/// ```
abstract final class OknoChat {
  /// The push data key the default [isChatPush] looks at.
  static const pushSourceKey = 'source';

  /// The value of [pushSourceKey] that marks a chat reply.
  static const pushSourceValue = 'okno_chat';

  static OknoLinkProvider? _linkProvider;
  static GlobalKey<NavigatorState>? _navigatorKey;
  static OknoAppearance _appearance = const OknoAppearance();
  static OknoPushMatcher _pushMatcher = _isDefaultChatPush;
  static OknoErrorHandler? _onError;

  /// Whether an agent replied since the customer last opened the chat.
  ///
  /// Set by [handlePush], cleared when the chat opens and by [markRead].
  static ValueListenable<bool> get hasUnread => OknoChatState.hasUnread;

  /// Whether the chat screen is on screen now.
  static ValueListenable<bool> get isOpen => OknoChatState.isOpen;

  /// The look the chat screen opens with.
  static OknoAppearance get appearance => _appearance;

  /// Remembers how to get a chat link and where to open the chat.
  ///
  /// Call once, before anything else. [navigatorKey] lets [open] work without
  /// a context. [isChatPush] replaces the default check of
  /// `source: okno_chat` in the push data. [onError] gets the errors the chat
  /// screen recovers from.
  static void setup({
    required OknoLinkProvider linkProvider,
    GlobalKey<NavigatorState>? navigatorKey,
    OknoAppearance appearance = const OknoAppearance(),
    OknoPushMatcher? isChatPush,
    OknoErrorHandler? onError,
  }) {
    _linkProvider = linkProvider;
    _navigatorKey = navigatorKey;
    _appearance = appearance;
    _pushMatcher = isChatPush ?? _isDefaultChatPush;
    _onError = onError;
  }

  /// Replaces the look of the chat screen from its next opening.
  static void setAppearance(OknoAppearance appearance) =>
      _appearance = appearance;

  /// Pushes the chat screen and completes when the customer leaves it.
  ///
  /// Uses [context]'s navigator, or the `navigatorKey` given to [setup].
  /// Does nothing while the chat is already open.
  static Future<void> open({BuildContext? context}) async {
    if (OknoChatState.isOpen.value) return;
    final linkProvider = _requireLinkProvider();
    final navigator = context != null
        ? Navigator.of(context)
        : _requireNavigatorKey().currentState;
    if (navigator == null) {
      throw StateError(
        'The navigatorKey given to OknoChat.setup is not attached to a '
        'Navigator yet.',
      );
    }
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => OknoChatPage(
          linkProvider: linkProvider,
          appearance: _appearance,
          onError: _onError,
        ),
      ),
    );
  }

  /// Whether a push's data is a chat reply.
  static bool isChatPush(Map<String, dynamic> data) => _pushMatcher(data);

  /// Marks the chat unread if the push is a chat reply and the chat is
  /// closed.
  ///
  /// Answers whether the push was the chat's, so the app can skip its own
  /// handling of it.
  static bool handlePush(Map<String, dynamic> data) {
    if (!isChatPush(data)) return false;
    if (!OknoChatState.isOpen.value) OknoChatState.hasUnread.value = true;
    return true;
  }

  /// Clears [hasUnread].
  static void markRead() => OknoChatState.hasUnread.value = false;

  /// Forgets the customer: clears [hasUnread] and the WebView's cookies and
  /// local storage. Call on logout.
  static Future<void> logout() async {
    OknoChatState.hasUnread.value = false;
    await WebViewCookieManager().clearCookies();
    await WebViewController().clearLocalStorage();
  }

  static bool _isDefaultChatPush(Map<String, dynamic> data) =>
      data[pushSourceKey] == pushSourceValue;

  static OknoLinkProvider _requireLinkProvider() =>
      _linkProvider ??
      (throw StateError('Call OknoChat.setup before using the chat.'));

  static GlobalKey<NavigatorState> _requireNavigatorKey() =>
      _navigatorKey ??
      (throw StateError(
        'Pass a context to OknoChat.open or a navigatorKey to OknoChat.setup.',
      ));

  /// Drops everything [setup] remembered; for tests.
  @visibleForTesting
  static void reset() {
    _linkProvider = null;
    _navigatorKey = null;
    _appearance = const OknoAppearance();
    _pushMatcher = _isDefaultChatPush;
    _onError = null;
    OknoChatState.reset();
  }
}
