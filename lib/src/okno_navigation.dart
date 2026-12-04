abstract final class OknoNavigation {
  static const _inPageSchemes = {'about', 'data', 'blob', 'javascript'};
  static const _webSchemes = {'http', 'https'};

  static bool staysInChat({required Uri? chat, required Uri target}) {
    if (_inPageSchemes.contains(target.scheme)) return true;
    if (chat == null) return true;
    return _webSchemes.contains(target.scheme) && target.host == chat.host;
  }
}
