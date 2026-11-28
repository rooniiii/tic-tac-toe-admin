import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/session_settings.dart';

/// Remembers on the device when the admin was last active, so the
/// inactivity logout also works after the app was closed or killed
/// (the in-memory timer is lost then, but Firebase keeps the login).
class AdminSessionStore {
  AdminSessionStore._();

  static final AdminSessionStore instance = AdminSessionStore._();

  static const String _lastActivityKey = 'admin_last_activity';
  static const String _idleMinutesKey = 'admin_idle_minutes';

  /// Saves at most this often while the admin keeps touching the screen.
  static const Duration _saveEvery = Duration(seconds: 10);

  DateTime? _lastSaved;

  /// Records activity now. With [force] it always writes (e.g. when the app
  /// goes to the background); otherwise writes are throttled.
  Future<void> recordActivity({bool force = false}) async {
    final now = DateTime.now();
    final last = _lastSaved;
    if (!force && last != null && now.difference(last) < _saveEvery) return;
    await saveActivityTime(now);
  }

  /// Saves the exact last-activity [time] (used when the app goes to the
  /// background, so throttled writes cannot leave an older value).
  Future<void> saveActivityTime(DateTime time) async {
    _lastSaved = time;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_lastActivityKey, time.millisecondsSinceEpoch);
    } catch (_) {}
  }

  /// Remembers the limit so it is known at start-up, even offline.
  Future<void> cacheIdleMinutes(int minutes) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_idleMinutesKey, minutes);
    } catch (_) {}
  }

  /// Forgets the activity time (logout / before a new login).
  Future<void> clear() async {
    _lastSaved = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_lastActivityKey);
    } catch (_) {}
  }

  /// Current limit: Firestore value if reachable, else the cached one,
  /// else the default.
  Future<Duration> idleTimeout() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('app_config')
          .doc('session')
          .get()
          .timeout(const Duration(seconds: 5));
      final settings = SessionSettings.fromMap(snap.data());
      await cacheIdleMinutes(settings.adminIdleMinutes);
      return settings.adminIdleTimeout;
    } catch (_) {}

    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getInt(_idleMinutesKey);
      if (cached != null) {
        return Duration(
          minutes: cached.clamp(SessionSettings.minAdminIdleMinutes,
              SessionSettings.maxAdminIdleMinutes),
        );
      }
    } catch (_) {}

    return SessionSettings.defaults.adminIdleTimeout;
  }

  /// True when the saved login has been unused for longer than the limit.
  /// A login without a saved activity time (fresh login) is never expired.
  Future<bool> isExpired() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final millis = prefs.getInt(_lastActivityKey);
      if (millis == null) return false;
      final last = DateTime.fromMillisecondsSinceEpoch(millis);
      final now = DateTime.now();
      // A clock moved backwards cannot be trusted: treat as expired.
      if (last.isAfter(now.add(const Duration(minutes: 5)))) return true;
      return now.difference(last) >= await idleTimeout();
    } catch (_) {
      return false;
    }
  }
}
