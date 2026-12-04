import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:okno_connector/okno_connector.dart';
import 'package:okno_connector/src/okno_chat_state.dart';
import 'package:okno_connector/src/okno_notifier.dart';
import 'package:okno_connector/src/okno_unread_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'fakes.dart';

const chatPush = {'source': 'okno_chat', 'title': 'Support', 'body': 'Hi'};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeNotifier notifier;

  Future<void> setUpChat({
    OknoUnreadProvider? unreadProvider,
    OknoNotificationAppearance notification =
        const OknoNotificationAppearance(),
    bool initializeNotifications = true,
  }) async {
    OknoChat.setup(
      linkProvider: () async => Uri.parse('https://ocno.space/app'),
      unreadProvider: unreadProvider,
      notification: notification,
      initializeNotifications: initializeNotifications,
    );
    await OknoChat.refreshUnread();
  }

  setUp(() {
    OknoChat.reset();
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    notifier = FakeNotifier();
    OknoChatState.notifier = notifier;
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  group('push matcher', () {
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
  });

  group('handlePush', () {
    test('another push changes nothing', () async {
      await setUpChat();

      expect(await OknoChat.handlePush({'source': 'orders'}), isFalse);
      expect(OknoChat.hasUnread.value, isFalse);
      expect(notifier.shown, isEmpty);
    });

    test('on Android draws the reply and marks it unread', () async {
      await setUpChat();

      expect(await OknoChat.handlePush(chatPush), isTrue);
      expect(OknoChat.hasUnread.value, isTrue);
      expect(notifier.shown, [chatPush]);
    });

    test('draws with the notification appearance of setup', () async {
      const appearance = OknoNotificationAppearance(
        channelId: 'alif_business_default',
        channelName: 'Default',
        icon: 'ic_notification',
      );
      await setUpChat(notification: appearance);

      await OknoChat.handlePush(chatPush);

      expect(notifier.appearances.single, same(appearance));
    });

    test('while the chat is open neither draws nor marks unread', () async {
      await setUpChat();
      OknoChatState.opened();

      expect(await OknoChat.handlePush(chatPush), isTrue);
      expect(OknoChat.hasUnread.value, isFalse);
      expect(notifier.shown, isEmpty);
    });

    test('on iOS only marks unread by default', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await setUpChat();

      expect(await OknoChat.handlePush(chatPush), isTrue);
      expect(OknoChat.hasUnread.value, isTrue);
      expect(notifier.shown, isEmpty);
    });

    test('on iOS draws with showInForegroundOnIOS', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await setUpChat(
        notification: const OknoNotificationAppearance(
          showInForegroundOnIOS: true,
        ),
      );

      await OknoChat.handlePush(chatPush);

      expect(notifier.shown, [chatPush]);
    });
  });

  group('handleBackgroundPush', () {
    test('saves unread to disk and draws on Android', () async {
      expect(await OknoChat.handleBackgroundPush(chatPush), isTrue);

      expect(await OknoUnreadStore().read(), isTrue);
      expect(notifier.initializeCount, 1);
      expect(notifier.shown, [chatPush]);
    });

    test('keeps the tap callback of setup in the same isolate', () async {
      await setUpChat();

      await OknoChat.handleBackgroundPush(chatPush);

      expect(notifier.initializeCount, 1);
      expect(notifier.onTap, isNotNull);
    });

    test('on iOS only saves unread, the system draws', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

      expect(await OknoChat.handleBackgroundPush(chatPush), isTrue);

      expect(await OknoUnreadStore().read(), isTrue);
      expect(notifier.shown, isEmpty);
    });

    test('ignores another push', () async {
      expect(await OknoChat.handleBackgroundPush({'source': 'x'}), isFalse);
      expect(await OknoUnreadStore().read(), isFalse);
    });

    test('uses the given matcher', () async {
      expect(
        await OknoChat.handleBackgroundPush({
          'type': 'support',
        }, isChatPush: (data) => data['type'] == 'support'),
        isTrue,
      );
    });
  });

  group('unread', () {
    test('a background reply shows after refresh', () async {
      await setUpChat();
      await OknoChat.handleBackgroundPush(chatPush);
      expect(OknoChat.hasUnread.value, isFalse);

      await OknoChat.refreshUnread();

      expect(OknoChat.hasUnread.value, isTrue);
    });

    test('survives a restart', () async {
      await setUpChat();
      await OknoChat.handlePush(chatPush);
      await pumpEventQueue();

      OknoChat.reset();
      OknoChatState.notifier = notifier;
      await setUpChat();

      expect(OknoChat.hasUnread.value, isTrue);
    });

    test('opening the chat clears it on disk', () async {
      await setUpChat();
      await OknoChat.handlePush(chatPush);

      OknoChatState.opened();
      await pumpEventQueue();

      expect(OknoChat.hasUnread.value, isFalse);
      expect(await OknoUnreadStore().read(), isFalse);
      expect(notifier.cancelCount, greaterThan(0));
    });

    test('markRead clears it on disk', () async {
      await setUpChat();
      await OknoChat.handlePush(chatPush);

      OknoChat.markRead();
      await pumpEventQueue();

      expect(OknoChat.hasUnread.value, isFalse);
      expect(await OknoUnreadStore().read(), isFalse);
    });

    test('logout clears it on disk', () async {
      await setUpChat();
      await OknoChat.handlePush(chatPush);

      await OknoChat.logout(clearWebViewData: false);

      expect(OknoChat.hasUnread.value, isFalse);
      expect(await OknoUnreadStore().read(), isFalse);
    });

    test('the unread provider overrides the local flag', () async {
      var remote = true;
      await setUpChat(unreadProvider: () async => remote);
      expect(OknoChat.hasUnread.value, isTrue);

      remote = false;
      await OknoChat.refreshUnread();

      expect(OknoChat.hasUnread.value, isFalse);
    });

    test('stays read while the chat is open', () async {
      await setUpChat(unreadProvider: () async => true);
      OknoChatState.opened();

      await OknoChat.refreshUnread();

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
        OknoChat.handleNotificationResponse(
          tapWithPayload(OknoNotificationPayload.value),
        ),
        isTrue,
      );
      expect(
        OknoChat.handleNotificationResponse(tapWithPayload('order:1')),
        isFalse,
      );
    });

    test('an opened chat push is the chat\'s', () async {
      await setUpChat();

      expect(OknoChat.handleOpenedPush(chatPush), isTrue);
      expect(OknoChat.handleOpenedPush({'source': 'orders'}), isFalse);
    });

    test('a launch from the chat notification is reported', () async {
      await setUpChat();
      expect(await OknoChat.openIfLaunchedFromChat(), isFalse);

      notifier.launched = true;

      expect(await OknoChat.openIfLaunchedFromChat(), isTrue);
    });
  });

  group('open', () {
    test('fails before setup', () {
      expect(OknoChat.open, throwsStateError);
    });

    test('fails without a context or a navigator key', () async {
      await setUpChat();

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
