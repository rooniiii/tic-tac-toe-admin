import 'package:cloud_firestore/cloud_firestore.dart';

/// Login timeouts, stored in Firestore at `app_config/session`.
///
/// * Player values are read by the game when it restores a saved login.
/// * [adminIdleMinutes] is used by every admin's panel for auto-logout.
///
/// Limits must match `firestore.rules` and the game's SessionManager.
class SessionSettings {
  static const int minPlayerIdleDays = 1;
  static const int maxPlayerIdleDays = 90;
  static const int minPlayerMaxAgeDays = 1;
  static const int maxPlayerMaxAgeDays = 365;
  static const int minAdminIdleMinutes = 1;
  static const int maxAdminIdleMinutes = 120;

  static const SessionSettings defaults = SessionSettings(
    playerIdleDays: 14,
    playerMaxAgeDays: 30,
    adminIdleMinutes: 15,
  );

  /// Player is logged out after this many days without opening the game.
  final int playerIdleDays;

  /// Player is logged out this many days after logging in, even if active.
  final int playerMaxAgeDays;

  /// Admin is logged out after this many minutes without touching the panel.
  final int adminIdleMinutes;

  final DateTime? updatedAt;

  const SessionSettings({
    required this.playerIdleDays,
    required this.playerMaxAgeDays,
    required this.adminIdleMinutes,
    this.updatedAt,
  });

  Duration get adminIdleTimeout => Duration(minutes: adminIdleMinutes);

  static int _int(Object? value, int fallback, int min, int max) =>
      value is num ? value.toInt().clamp(min, max) : fallback;

  factory SessionSettings.fromMap(Map<String, dynamic>? data) {
    if (data == null) return defaults;
    return SessionSettings(
      playerIdleDays: _int(data['playerIdleDays'], defaults.playerIdleDays,
          minPlayerIdleDays, maxPlayerIdleDays),
      playerMaxAgeDays: _int(data['playerMaxAgeDays'],
          defaults.playerMaxAgeDays, minPlayerMaxAgeDays, maxPlayerMaxAgeDays),
      adminIdleMinutes: _int(data['adminIdleMinutes'],
          defaults.adminIdleMinutes, minAdminIdleMinutes, maxAdminIdleMinutes),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
        'playerIdleDays': playerIdleDays,
        'playerMaxAgeDays': playerMaxAgeDays,
        'adminIdleMinutes': adminIdleMinutes,
      };
}
