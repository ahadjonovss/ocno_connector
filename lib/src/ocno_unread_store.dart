import 'package:shared_preferences/shared_preferences.dart';

class OcnoUnreadStore {
  OcnoUnreadStore({SharedPreferencesAsync? preferences})
    : _preferences = preferences;

  static const key = 'ocno_connector.has_unread';

  SharedPreferencesAsync? _preferences;

  SharedPreferencesAsync get _prefs =>
      _preferences ??= SharedPreferencesAsync();

  Future<bool> read() async => await _prefs.getBool(key) ?? false;

  Future<void> write(bool hasUnread) =>
      hasUnread ? _prefs.setBool(key, true) : _prefs.remove(key);
}
