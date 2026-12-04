import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocno_connector/src/ocno_link_cache.dart';

void main() {
  late DateTime now;
  late int calls;

  OcnoLinkCache cache({Future<Uri> Function()? provider}) => OcnoLinkCache(
    provider:
        provider ??
        () async => Uri.parse('https://ocno.space/app#t=${++calls}'),
    now: () => now,
  );

  setUp(() {
    now = DateTime(2026, 12, 4, 10);
    calls = 0;
  });

  test('fetches the first link', () async {
    final link = await cache().get();

    expect(link.uri.fragment, 't=1');
    expect(link.fromCache, isFalse);
  });

  test('reuses a link within its ttl', () async {
    final links = cache();
    await links.get();

    now = now.add(const Duration(hours: 22, minutes: 59));
    final link = await links.get();

    expect(link.uri.fragment, 't=1');
    expect(link.fromCache, isTrue);
    expect(calls, 1);
  });

  test('fetches again once the ttl is over', () async {
    final links = cache();
    await links.get();

    now = now.add(const Duration(hours: 23));
    final link = await links.get();

    expect(link.uri.fragment, 't=2');
    expect(link.fromCache, isFalse);
  });

  test('refresh skips the cache', () async {
    final links = cache();
    await links.get();

    final link = await links.get(refresh: true);

    expect(link.uri.fragment, 't=2');
    expect(link.fromCache, isFalse);
  });

  test('shares one request between callers at once', () async {
    final links = cache();

    final results = await Future.wait([links.get(), links.get()]);

    expect(calls, 1);
    expect(results.map((link) => link.uri.fragment), ['t=1', 't=1']);
  });

  test('clear drops the link', () async {
    final links = cache();
    await links.get();

    links.clear();

    expect(links.hasFreshLink, isFalse);
    expect((await links.get()).uri.fragment, 't=2');
  });

  test('a request running during clear is not kept', () async {
    final pending = Completer<Uri>();
    final links = cache(provider: () => pending.future);

    final first = links.get();
    links.clear();
    pending.complete(Uri.parse('https://ocno.space/app#t=old'));
    await first;

    expect(links.hasFreshLink, isFalse);
  });

  test('a failed request is not kept', () async {
    var fail = true;
    final links = cache(
      provider: () async {
        if (fail) throw StateError('backend down');
        return Uri.parse('https://ocno.space/app#t=ok');
      },
    );

    await expectLater(links.get(), throwsStateError);
    fail = false;

    expect((await links.get()).uri.fragment, 't=ok');
  });
}
