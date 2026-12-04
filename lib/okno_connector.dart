/// okno space in-app support chat for Flutter apps.
///
/// okno space has no mobile SDK: the chat is a web page the app opens in a
/// WebView. Set up `OknoChat` once with a link provider that calls your
/// backend, then call `OknoChat.open` from the Support button.
library;

export 'package:okno_connector/src/okno_appearance.dart';
export 'package:okno_connector/src/okno_chat.dart';
export 'package:okno_connector/src/okno_chat_page.dart';
export 'package:okno_connector/src/okno_notification_appearance.dart';
export 'package:okno_connector/src/okno_types.dart';
