import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:okno_connector/src/okno_appearance.dart';
import 'package:okno_connector/src/okno_chat_page.dart';
import 'package:okno_connector/src/okno_chat_state.dart';
import 'package:webview_flutter/webview_flutter.dart';

typedef OknoLinkProvider = Future<Uri> Function();
typedef OknoPushMatcher = bool Function(Map<String, dynamic> data);
typedef OknoErrorHandler = void Function(Object error, StackTrace stackTrace);

abstract final class OknoChat {
  static const pushSourceKey = 'source';
  static const pushSourceValue = 'okno_chat';

  static OknoLinkProvider? _linkProvider;
  static GlobalKey<NavigatorState>? _navigatorKey;
  static OknoAppearance _appearance = const OknoAppearance();
  static OknoPushMatcher _pushMatcher = _isDefaultChatPush;
  static OknoErrorHandler? _onError;

  static ValueListenable<bool> get hasUnread => OknoChatState.hasUnread;

  static ValueListenable<bool> get isOpen => OknoChatState.isOpen;

  static OknoAppearance get appearance => _appearance;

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

  static void setAppearance(OknoAppearance appearance) =>
      _appearance = appearance;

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

  static bool isChatPush(Map<String, dynamic> data) => _pushMatcher(data);

  static bool handlePush(Map<String, dynamic> data) {
    if (!isChatPush(data)) return false;
    if (!OknoChatState.isOpen.value) OknoChatState.hasUnread.value = true;
    return true;
  }

  static void markRead() => OknoChatState.hasUnread.value = false;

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
