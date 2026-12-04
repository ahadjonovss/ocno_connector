import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocno_connector/ocno_connector.dart';
import 'package:ocno_connector/src/ocno_chat_state.dart';
import 'package:ocno_connector/src/ocno_notifier.dart';
import 'package:ocno_connector/src/ocno_unread_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'fakes.dart';

const chatPush = {'source': 'ocno_chat', 'title': 'Support', 'body': 'Hi'};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeNotifier notifier;

  Future<void> setUpChat({
    OcnoUnreadProvider? unreadProvider,
    OcnoNotificationAppearance notification =
        const OcnoNotificationAppearance(),
    bool initializeNotifications = true,
  }) async {
    OcnoChat.setup(
      linkProvider: () async => Uri.parse('https://ocno.space/app'),
      unreadProvider: unreadProvider,
      notification: notification,
      initializeNotifications: initializeNotifications,
    );
    await OcnoChat.refreshUnread();
  }

  setUp(() {
    OcnoChat.reset();
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    notifier = FakeNotifier();
    OcnoChatState.notifier = notifier;
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  group('push matcher', () {
    test('recognises the default chat push', () {
      expect(OcnoChat.isChatPush({'source': 'ocno_chat'}), isTrue);
      expect(OcnoChat.isChatPush({'source': 'orders'}), isFalse);
      expect(OcnoChat.isChatPush({}), isFalse);
    });

    test('uses the matcher given to setup', () {
      OcnoChat.setup(
        linkProvider: () async => Uri.parse('https://ocno.space'),
        isChatPush: (data) => data['type'] == 'support',
      );

      expect(OcnoChat.isChatPush({'type': 'support'}), isTrue);
      expect(OcnoChat.isChatPush({'source': 'ocno_chat'}), isFalse);
    });
  });

  group('handlePush', () {
    test('another push changes nothing', () async {
      await setUpChat();

      expect(await OcnoChat.handlePush({'source': 'orders'}), isFalse);
      expect(OcnoChat.hasUnread.value, isFalse);
      expect(notifier.shown, isEmpty);
    });

    test('on Android draws the reply and marks it unread', () async {
      await setUpChat();

      expect(await OcnoChat.handlePush(chatPush), isTrue);
      expect(OcnoChat.hasUnread.value, isTrue);
      expect(notifier.shown, [chatPush]);
    });

    test('draws with the notification appearance of setup', () async {
      const appearance = OcnoNotificationAppearance(
        channelId: 'alif_business_default',
        channelName: 'Default',
        icon: 'ic_notification',
      );
      await setUpChat(notification: appearance);

      await OcnoChat.handlePush(chatPush);

      expect(notifier.appearances.single, same(appearance));
    });

    test('while the chat is open neither draws nor marks unread', () async {
      await setUpChat();
      OcnoChatState.opened();

      expect(await OcnoChat.handlePush(chatPush), isTrue);
      expect(OcnoChat.hasUnread.value, isFalse);
      expect(notifier.shown, isEmpty);
    });

    test('on iOS only marks unread by default', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await setUpChat();

      expect(await OcnoChat.handlePush(chatPush), isTrue);
      expect(OcnoChat.hasUnread.value, isTrue);
      expect(notifier.shown, isEmpty);
    });

    test('on iOS draws with showInForegroundOnIOS', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await setUpChat(
        notification: const OcnoNotificationAppearance(
          showInForegroundOnIOS: true,
        ),
      );

      await OcnoChat.handlePush(chatPush);

      expect(notifier.shown, [chatPush]);
    });
  });

  group('handleBackgroundPush', () {
    test('saves unread to disk and draws on Android', () async {
      expect(await OcnoChat.handleBackgroundPush(chatPush), isTrue);

      expect(await OcnoUnreadStore().read(), isTrue);
      expect(notifier.initializeCount, 1);
      expect(notifier.shown, [chatPush]);
    });

    test('keeps the tap callback of setup in the same isolate', () async {
      await setUpChat();

      await OcnoChat.handleBackgroundPush(chatPush);

      expect(notifier.initializeCount, 1);
      expect(notifier.onTap, isNotNull);
    });

    test('on iOS only saves unread, the system draws', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

      expect(await OcnoChat.handleBackgroundPush(chatPush), isTrue);

      expect(await OcnoUnreadStore().read(), isTrue);
      expect(notifier.shown, isEmpty);
    });

    test('ignores another push', () async {
      expect(await OcnoChat.handleBackgroundPush({'source': 'x'}), isFalse);
      expect(await OcnoUnreadStore().read(), isFalse);
    });

    test('uses the given matcher', () async {
      expect(
        await OcnoChat.handleBackgroundPush({
          'type': 'support',
        }, isChatPush: (data) => data['type'] == 'support'),
        isTrue,
      );
    });
  });

  group('unread', () {
    test('a background reply shows after refresh', () async {
      await setUpChat();
      await OcnoChat.handleBackgroundPush(chatPush);
      expect(OcnoChat.hasUnread.value, isFalse);

      await OcnoChat.refreshUnread();

      expect(OcnoChat.hasUnread.value, isTrue);
    });

    test('survives a restart', () async {
      await setUpChat();
      await OcnoChat.handlePush(chatPush);
      await pumpEventQueue();

      OcnoChat.reset();
      OcnoChatState.notifier = notifier;
      await setUpChat();

      expect(OcnoChat.hasUnread.value, isTrue);
    });

    test('opening the chat clears it on disk', () async {
      await setUpChat();
      await OcnoChat.handlePush(chatPush);

      OcnoChatState.opened();
      await pumpEventQueue();

      expect(OcnoChat.hasUnread.value, isFalse);
      expect(await OcnoUnreadStore().read(), isFalse);
      expect(notifier.cancelCount, greaterThan(0));
    });

    test('markRead clears it on disk', () async {
      await setUpChat();
      await OcnoChat.handlePush(chatPush);

      OcnoChat.markRead();
      await pumpEventQueue();

      expect(OcnoChat.hasUnread.value, isFalse);
      expect(await OcnoUnreadStore().read(), isFalse);
    });

    test('logout clears it on disk', () async {
      await setUpChat();
      await OcnoChat.handlePush(chatPush);

      await OcnoChat.logout(clearWebViewData: false);

      expect(OcnoChat.hasUnread.value, isFalse);
      expect(await OcnoUnreadStore().read(), isFalse);
    });

    test('the unread provider overrides the local flag', () async {
      var remote = true;
      await setUpChat(unreadProvider: () async => remote);
      expect(OcnoChat.hasUnread.value, isTrue);

      remote = false;
      await OcnoChat.refreshUnread();

      expect(OcnoChat.hasUnread.value, isFalse);
    });

    test('stays read while the chat is open', () async {
      await setUpChat(unreadProvider: () async => true);
      OcnoChatState.opened();

      await OcnoChat.refreshUnread();

      expect(OcnoChat.hasUnread.value, isFalse);
    });

    test('stays open until every chat page is closed', () {
      OcnoChatState.opened();
      OcnoChatState.opened();
      OcnoChatState.closed();
      expect(OcnoChat.isOpen.value, isTrue);

      OcnoChatState.closed();
      expect(OcnoChat.isOpen.value, isFalse);
    });
  });

  group('taps', () {
    test('setup initializes notifications with its tap callback', () async {
      await setUpChat();

      expect(notifier.initializeCount, 1);
      expect(notifier.onTap, isNotNull);
    });

    test('setup leaves notifications to the app when asked', () async {
      await setUpChat(initializeNotifications: false);

      expect(notifier.initializeCount, 0);
    });

    test('a tap on the chat notification is the chat\'s', () async {
      await setUpChat();

      expect(
        OcnoChat.handleNotificationResponse(
          tapWithPayload(OcnoNotificationPayload.value),
        ),
        isTrue,
      );
      expect(
        OcnoChat.handleNotificationResponse(tapWithPayload('order:1')),
        isFalse,
      );
    });

    test('an opened chat push is the chat\'s', () async {
      await setUpChat();

      expect(OcnoChat.handleOpenedPush(chatPush), isTrue);
      expect(OcnoChat.handleOpenedPush({'source': 'orders'}), isFalse);
    });

    test('a launch from the chat notification is reported', () async {
      await setUpChat();
      expect(await OcnoChat.openIfLaunchedFromChat(), isFalse);

      notifier.launched = true;

      expect(await OcnoChat.openIfLaunchedFromChat(), isTrue);
    });
  });

  group('open', () {
    test('fails before setup', () {
      expect(OcnoChat.open, throwsStateError);
    });

    test('fails without a context or a navigator key', () async {
      await setUpChat();

      expect(OcnoChat.open, throwsStateError);
    });

    test('fails while the navigator key is not attached', () {
      OcnoChat.setup(
        linkProvider: () async => Uri.parse('https://ocno.space'),
        navigatorKey: GlobalKey<NavigatorState>(),
      );

      expect(OcnoChat.open, throwsStateError);
    });
  });
}
