import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:okno_connector/okno_connector.dart';
import 'package:okno_connector/src/okno_chat_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(OknoChat.reset);

  group('push', () {
    test('recognises the default chat push', () {
      expect(OknoChat.isChatPush({'source': 'okno_chat'}), isTrue);
      expect(OknoChat.isChatPush({'source': 'orders'}), isFalse);
      expect(OknoChat.isChatPush({}), isFalse);
    });

    test('uses the matcher given to setup', () {
      OknoChat.setup(
        linkProvider: () async => Uri.parse('https://ocno.space'),
        isChatPush: (data) => data['type'] == 'support',
      );

      expect(OknoChat.isChatPush({'type': 'support'}), isTrue);
      expect(OknoChat.isChatPush({'source': 'okno_chat'}), isFalse);
    });

    test('a chat push marks the chat unread while it is closed', () {
      expect(OknoChat.handlePush({'source': 'okno_chat'}), isTrue);
      expect(OknoChat.hasUnread.value, isTrue);
    });

    test('a chat push leaves the chat read while it is open', () {
      OknoChatState.opened();

      expect(OknoChat.handlePush({'source': 'okno_chat'}), isTrue);
      expect(OknoChat.hasUnread.value, isFalse);
    });

    test('another push changes nothing', () {
      expect(OknoChat.handlePush({'source': 'orders'}), isFalse);
      expect(OknoChat.hasUnread.value, isFalse);
    });
  });

  group('open state', () {
    test('opening the chat clears the unread flag', () {
      OknoChat.handlePush({'source': 'okno_chat'});

      OknoChatState.opened();

      expect(OknoChat.isOpen.value, isTrue);
      expect(OknoChat.hasUnread.value, isFalse);
    });

    test('stays open until every chat page is closed', () {
      OknoChatState.opened();
      OknoChatState.opened();
      OknoChatState.closed();
      expect(OknoChat.isOpen.value, isTrue);

      OknoChatState.closed();
      expect(OknoChat.isOpen.value, isFalse);
    });

    test('markRead clears the unread flag', () {
      OknoChat.handlePush({'source': 'okno_chat'});

      OknoChat.markRead();

      expect(OknoChat.hasUnread.value, isFalse);
    });
  });

  group('open', () {
    test('fails before setup', () {
      expect(OknoChat.open, throwsStateError);
    });

    test('fails without a context or a navigator key', () {
      OknoChat.setup(linkProvider: () async => Uri.parse('https://ocno.space'));

      expect(OknoChat.open, throwsStateError);
    });

    test('fails while the navigator key is not attached', () {
      OknoChat.setup(
        linkProvider: () async => Uri.parse('https://ocno.space'),
        navigatorKey: GlobalKey<NavigatorState>(),
      );

      expect(OknoChat.open, throwsStateError);
    });
  });
}
