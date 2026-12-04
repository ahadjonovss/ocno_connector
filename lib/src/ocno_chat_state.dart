import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ocno_connector/src/ocno_link_cache.dart';
import 'package:ocno_connector/src/ocno_notifier.dart';
import 'package:ocno_connector/src/ocno_types.dart';
import 'package:ocno_connector/src/ocno_unread_store.dart';

abstract final class OcnoChatState {
  static final hasUnread = ValueNotifier(false);
  static final isOpen = ValueNotifier(false);

  static OcnoUnreadStore store = OcnoUnreadStore();
  static OcnoNotifier notifier = FlutterOcnoNotifier();
  static OcnoLinkCache? linkCache;
  static OcnoErrorHandler? onError;
  static var notificationsInitialized = false;

  static var _openPages = 0;

  static OcnoLinkCache requireLinkCache() =>
      linkCache ??
      (throw StateError('Call OcnoChat.setup before using the chat.'));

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
    store = OcnoUnreadStore();
    notifier = FlutterOcnoNotifier();
    linkCache = null;
    onError = null;
    notificationsInitialized = false;
  }
}
