import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:ocno_connector/ocno_connector.dart';

final _navigatorKey = GlobalKey<NavigatorState>();
final _chatLink = TextEditingController();

const _replyPush = {
  OcnoChat.pushSourceKey: OcnoChat.pushSourceValue,
  'title': 'Support',
  'body': 'Your order is on its way',
};

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  OcnoChat.setup(
    linkProvider: () async => Uri.parse(_chatLink.text.trim()),
    navigatorKey: _navigatorKey,
    appearance: const OcnoAppearance(title: 'Help center'),
    notification: const OcnoNotificationAppearance(channelName: 'Help center'),
    onError: (error, stackTrace) => debugPrint('okno chat: $error'),
  );
  runApp(const ExampleApp());
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => unawaited(OcnoChat.openIfLaunchedFromChat()),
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
        () => OcnoChat.handleBackgroundPush(
          _replyPush,
          notification: const OcnoNotificationAppearance(
            channelName: 'Help center',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ocno_connector')),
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
            onPressed: OcnoChat.prefetchLink,
            child: Text('Prefetch the link'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _allowNotifications,
            child: const Text('Allow notifications'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => OcnoChat.handlePush(_replyPush),
            child: const Text('Simulate a foreground reply'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => _simulateBackgroundReply(context),
            child: const Text('Simulate a background reply'),
          ),
          const SizedBox(height: 8),
          const OutlinedButton(
            onPressed: OcnoChat.logout,
            child: Text('Log out'),
          ),
        ],
      ),
      floatingActionButton: ValueListenableBuilder(
        valueListenable: OcnoChat.hasUnread,
        builder: (context, hasUnread, child) => FloatingActionButton(
          onPressed: OcnoChat.open,
          child: Badge(isLabelVisible: hasUnread, child: child),
        ),
        child: const Icon(Icons.support_agent),
      ),
    );
  }
}
