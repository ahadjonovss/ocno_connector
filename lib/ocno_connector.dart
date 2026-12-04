/// okno space in-app support chat for Flutter apps.
///
/// okno space has no mobile SDK: the chat is a web page the app opens in a
/// WebView. Set up `OcnoChat` once with a link provider that calls your
/// backend, then call `OcnoChat.open` from the Support button.
library;

export 'package:ocno_connector/src/ocno_appearance.dart';
export 'package:ocno_connector/src/ocno_chat.dart';
export 'package:ocno_connector/src/ocno_chat_page.dart';
export 'package:ocno_connector/src/ocno_notification_appearance.dart';
export 'package:ocno_connector/src/ocno_types.dart';
