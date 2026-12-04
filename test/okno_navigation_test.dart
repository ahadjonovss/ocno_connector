import 'package:flutter_test/flutter_test.dart';
import 'package:okno_connector/src/okno_navigation.dart';

void main() {
  bool staysInChat(String target, {Set<String> hosts = const {'ocno.space'}}) =>
      OknoNavigation.staysInChat(chatHosts: hosts, target: Uri.parse(target));

  test('pages of the chat host stay in the chat', () {
    expect(staysInChat('https://ocno.space/api/widget/app?lang=ur'), isTrue);
    expect(staysInChat('http://ocno.space/other'), isTrue);
    expect(staysInChat('https://OCNO.space/other'), isTrue);
  });

  test('subdomains of the chat host stay in the chat', () {
    expect(staysInChat('https://app.ocno.space/chat'), isTrue);
    expect(staysInChat('https://cdn.ocno.space/file.pdf'), isTrue);
  });

  test('look-alike hosts open outside', () {
    expect(staysInChat('https://evilocno.space'), isFalse);
    expect(staysInChat('https://ocno.space.evil.com'), isFalse);
  });

  test('hosts the first load redirected to stay in the chat', () {
    const hosts = {'ocno.space', 'chat.okno.io'};

    expect(staysInChat('https://chat.okno.io/room', hosts: hosts), isTrue);
    expect(staysInChat('https://alif.uz', hosts: hosts), isFalse);
  });

  test('in-page urls stay in the chat', () {
    expect(staysInChat('about:blank'), isTrue);
    expect(staysInChat('blob:https://ocno.space/123'), isTrue);
    expect(staysInChat('data:text/plain,hi'), isTrue);
  });

  test('other hosts open outside', () {
    expect(staysInChat('https://alif.uz/offer'), isFalse);
  });

  test('app schemes open outside', () {
    expect(staysInChat('tel:+923001234567'), isFalse);
    expect(staysInChat('mailto:help@example.com'), isFalse);
    expect(staysInChat('whatsapp://send?phone=923001234567'), isFalse);
  });

  test('everything stays before the chat is loaded', () {
    expect(staysInChat('https://alif.uz', hosts: const {}), isTrue);
  });

  test('isWeb is http and https only', () {
    expect(OknoNavigation.isWeb(Uri.parse('https://ocno.space')), isTrue);
    expect(OknoNavigation.isWeb(Uri.parse('http://ocno.space')), isTrue);
    expect(OknoNavigation.isWeb(Uri.parse('tel:1')), isFalse);
  });
}
