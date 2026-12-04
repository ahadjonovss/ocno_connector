import 'package:flutter/material.dart';
import 'package:okno_connector/okno_connector.dart';

final _navigatorKey = GlobalKey<NavigatorState>();
final _chatLink = TextEditingController();

void main() {
  OknoChat.setup(
    linkProvider: () async => Uri.parse(_chatLink.text.trim()),
    navigatorKey: _navigatorKey,
    appearance: const OknoAppearance(title: 'Help center'),
    onError: (error, stackTrace) => debugPrint('okno chat: $error'),
  );
  runApp(const ExampleApp());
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('okno_connector')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _chatLink,
              decoration: const InputDecoration(
                labelText: 'Chat url from POST /api/v1/app-chat/sessions',
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => OknoChat.handlePush({
                OknoChat.pushSourceKey: OknoChat.pushSourceValue,
              }),
              child: const Text('Simulate a reply push'),
            ),
          ],
        ),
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
