import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:okno_connector/okno_connector.dart';

final _navigatorKey = GlobalKey<NavigatorState>();
final _chatLink = TextEditingController();

const _replyPush = {
  OknoChat.pushSourceKey: OknoChat.pushSourceValue,
  'title': 'Support',
  'body': 'Your order is on its way',
};

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  OknoChat.setup(
    linkProvider: () async => Uri.parse(_chatLink.text.trim()),
    navigatorKey: _navigatorKey,
    appearance: const OknoAppearance(title: 'Help center'),
    notification: const OknoNotificationAppearance(channelName: 'Help center'),
    onError: (error, stackTrace) => debugPrint('okno chat: $error'),
  );
  runApp(const ExampleApp());
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => unawaited(OknoChat.openIfLaunchedFromChat()),
  );
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(navigatorKey: _navigatorKey, home: const HomePage());
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  Future<void> _allowNotifications() async {
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    await plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, sound: true);
  }

  void _simulateBackgroundReply(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Leave the app now: the reply comes in 5 seconds.'),
      ),
    );
    unawaited(
      Future<void>.delayed(
        const Duration(seconds: 5),
        () => OknoChat.handleBackgroundPush(
          _replyPush,
          notification: const OknoNotificationAppearance(
            channelName: 'Help center',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('okno_connector')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _chatLink,
            decoration: const InputDecoration(
              labelText: 'Chat url from POST /api/v1/app-chat/sessions',
            ),
          ),
          const SizedBox(height: 16),
          const FilledButton.tonal(
            onPressed: OknoChat.prefetchLink,
            child: Text('Prefetch the link'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _allowNotifications,
            child: const Text('Allow notifications'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => OknoChat.handlePush(_replyPush),
            child: const Text('Simulate a foreground reply'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => _simulateBackgroundReply(context),
            child: const Text('Simulate a background reply'),
          ),
          const SizedBox(height: 8),
          const OutlinedButton(
            onPressed: OknoChat.logout,
            child: Text('Log out'),
          ),
        ],
      ),
      floatingActionButton: ValueListenableBuilder(
        valueListenable: OknoChat.hasUnread,
        builder: (context, hasUnread, child) => FloatingActionButton(
          onPressed: OknoChat.open,
          child: Badge(isLabelVisible: hasUnread, child: child),
        ),
        child: const Icon(Icons.support_agent),
      ),
    );
  }
}
