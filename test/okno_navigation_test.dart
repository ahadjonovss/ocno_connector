import 'package:flutter_test/flutter_test.dart';
import 'package:okno_connector/src/okno_navigation.dart';

void main() {
  final chat = Uri.parse('https://ocno.space/api/widget/app?lang=en#t=abc');

  bool staysInChat(String target) =>
      OknoNavigation.staysInChat(chat: chat, target: Uri.parse(target));

  test('pages of the chat host stay in the chat', () {
    expect(staysInChat('https://ocno.space/api/widget/app?lang=ur'), isTrue);
    expect(staysInChat('http://ocno.space/other'), isTrue);
  });

  test('in-page urls stay in the chat', () {
    expect(staysInChat('about:blank'), isTrue);
    expect(staysInChat('blob:https://ocno.space/123'), isTrue);
    expect(staysInChat('data:text/plain,hi'), isTrue);
  });

  test('other hosts open outside', () {
    expect(staysInChat('https://alif.uz/offer'), isFalse);
    expect(staysInChat('https://cdn.ocno.space/file.pdf'), isFalse);
  });

  test('app schemes open outside', () {
    expect(staysInChat('tel:+923001234567'), isFalse);
    expect(staysInChat('mailto:help@example.com'), isFalse);
    expect(staysInChat('whatsapp://send?phone=923001234567'), isFalse);
  });

  test('everything stays before the chat is loaded', () {
    expect(
      OknoNavigation.staysInChat(
        chat: null,
        target: Uri.parse('https://alif.uz'),
      ),
      isTrue,
    );
  });
}
