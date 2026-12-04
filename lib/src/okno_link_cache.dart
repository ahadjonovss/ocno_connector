import 'package:okno_connector/src/okno_types.dart';

typedef OknoLink = ({Uri uri, bool fromCache});

class OknoLinkCache {
  OknoLinkCache({
    required this.provider,
    this.ttl = const Duration(hours: 23),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final OknoLinkProvider provider;
  final Duration ttl;
  final DateTime Function() _now;

  Uri? _link;
  DateTime? _expiresAt;
  Future<Uri>? _pending;
  var _generation = 0;

  bool get hasFreshLink {
    final expiresAt = _expiresAt;
    return _link != null && expiresAt != null && _now().isBefore(expiresAt);
  }

  Future<OknoLink> get({bool refresh = false}) async {
    final cached = _link;
    if (!refresh && cached != null && hasFreshLink) {
      return (uri: cached, fromCache: true);
    }
    final uri = await (_pending ??= _fetch());
    return (uri: uri, fromCache: false);
  }

  void clear() {
    _generation++;
    _link = null;
    _expiresAt = null;
    _pending = null;
  }

  Future<Uri> _fetch() async {
    final generation = _generation;
    try {
      final uri = await provider();
      if (generation == _generation) {
        _link = uri;
        _expiresAt = _now().add(ttl);
      }
      return uri;
    } finally {
      if (generation == _generation) _pending = null;
    }
  }
}
