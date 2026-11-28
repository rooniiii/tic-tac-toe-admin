import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/session_settings.dart';
import 'admin_log_service.dart';

/// Reads and saves the login timeouts (`app_config/session`).
class SessionSettingsService {
  late final DocumentReference<Map<String, dynamic>> _doc =
      FirebaseFirestore.instance.collection('app_config').doc('session');
  final AdminLogService _log = AdminLogService();

  /// Live settings; defaults while the document does not exist yet.
  Stream<SessionSettings> watch() =>
      _doc.snapshots().map((s) => SessionSettings.fromMap(s.data()));

  Future<void> save(SessionSettings settings) async {
    if (settings.playerMaxAgeDays < settings.playerIdleDays) {
      throw Exception(
        'Maximum login age must be at least the inactivity limit.',
      );
    }

    await _doc.set({
      ...settings.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': FirebaseAuth.instance.currentUser?.uid ?? '',
    });

    await _log.log(
      AdminAction.sessionSettingsChanged,
      targetName: 'Session timeouts',
      details: 'Players: ${settings.playerIdleDays} d inactive / '
          '${settings.playerMaxAgeDays} d max • '
          'Admins: ${settings.adminIdleMinutes} min inactive',
    );
  }
}
