abstract final class OcnoNavigation {
  static const _inPageSchemes = {'about', 'data', 'blob', 'javascript'};
  static const _webSchemes = {'http', 'https'};

  static bool isWeb(Uri target) => _webSchemes.contains(target.scheme);

  static bool staysInChat({
    required Set<String> chatHosts,
    required Uri target,
  }) {
    if (_inPageSchemes.contains(target.scheme)) return true;
    if (chatHosts.isEmpty) return true;
    if (!isWeb(target)) return false;
    final host = target.host.toLowerCase();
    return chatHosts.any((chat) => host == chat || host.endsWith('.$chat'));
  }
}
