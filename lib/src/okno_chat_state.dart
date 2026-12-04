import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:okno_connector/src/okno_link_cache.dart';
import 'package:okno_connector/src/okno_notifier.dart';
import 'package:okno_connector/src/okno_types.dart';
import 'package:okno_connector/src/okno_unread_store.dart';

abstract final class OknoChatState {
  static final hasUnread = ValueNotifier(false);
  static final isOpen = ValueNotifier(false);

  static OknoUnreadStore store = OknoUnreadStore();
  static OknoNotifier notifier = FlutterOknoNotifier();
  static OknoLinkCache? linkCache;
  static OknoErrorHandler? onError;
  static var notificationsInitialized = false;

  static var _openPages = 0;

  static OknoLinkCache requireLinkCache() =>
      linkCache ??
      (throw StateError('Call OknoChat.setup before using the chat.'));

  static void opened() {
    _openPages++;
    isOpen.value = true;
    setUnread(false);
    unawaited(guard(notifier.cancel));
  }

  static void closed() {
    if (_openPages > 0) _openPages--;
    isOpen.value = _openPages > 0;
  }

  static void setUnread(bool value) {
    hasUnread.value = value;
    unawaited(guard(() => store.write(value)));
  }

  static Future<void> guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (error, stackTrace) {
      onError?.call(error, stackTrace);
    }
  }

  static void reset() {
    _openPages = 0;
    isOpen.value = false;
    hasUnread.value = false;
    store = OknoUnreadStore();
    notifier = FlutterOknoNotifier();
    linkCache = null;
    onError = null;
    notificationsInitialized = false;
  }
}
