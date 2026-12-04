import 'package:flutter/foundation.dart';

abstract final class OknoChatState {
  static final hasUnread = ValueNotifier(false);
  static final isOpen = ValueNotifier(false);

  static var _openPages = 0;

  static void opened() {
    _openPages++;
    isOpen.value = true;
    hasUnread.value = false;
  }

  static void closed() {
    if (_openPages > 0) _openPages--;
    isOpen.value = _openPages > 0;
  }

  static void reset() {
    _openPages = 0;
    isOpen.value = false;
    hasUnread.value = false;
  }
}
