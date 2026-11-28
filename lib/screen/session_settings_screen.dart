import 'package:flutter/material.dart';

import '../models/session_settings.dart';
import '../services/session_settings_service.dart';
import '../theme/app_theme.dart';

/// Lets admins choose when players and admins are logged out automatically.
class SessionSettingsScreen extends StatefulWidget {
  const SessionSettingsScreen({super.key});

  @override
  State<SessionSettingsScreen> createState() => _SessionSettingsScreenState();
}

class _SessionSettingsScreenState extends State<SessionSettingsScreen> {
  final SessionSettingsService _service = SessionSettingsService();
  late final Stream<SessionSettings> _stream = _service.watch();

  /// Values being edited; null until the stored settings arrive.
  SessionSettings? _draft;
  SessionSettings? _saved;
  bool _saving = false;

  bool get _dirty =>
      _draft != null &&
      _saved != null &&
      (_draft!.playerIdleDays != _saved!.playerIdleDays ||
          _draft!.playerMaxAgeDays != _saved!.playerMaxAgeDays ||
          _draft!.adminIdleMinutes != _saved!.adminIdleMinutes);

  void _update({int? idle, int? maxAge, int? admin}) {
    final d = _draft!;
    var newIdle = idle ?? d.playerIdleDays;
    var newMax = maxAge ?? d.playerMaxAgeDays;
    // Keep "max age >= inactivity" so the form can never be invalid.
    if (idle != null && newMax < newIdle) newMax = newIdle;
    if (maxAge != null && newIdle > newMax) newIdle = newMax;

    setState(() {
      _draft = SessionSettings(
        playerIdleDays: newIdle,
        playerMaxAgeDays: newMax,
        adminIdleMinutes: admin ?? d.adminIdleMinutes,
      );
    });
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _save() async {
    if (_saving || _draft == null) return;
    setState(() => _saving = true);
    try {
      await _service.save(_draft!);
      _message('Session settings saved.');
    } catch (e) {
      _message('Save failed: ${e.toString().replaceFirst('Exception: ', '')}');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _section({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    return Card(
      color: AppTheme.surface,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: color.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(color: Colors.white60, fontSize: 12),
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }

  /// "1 day" / "14 days"; [unit] is given in plural ("days", "min").
  static String _plural(int value, String unit) =>
      value == 1 && unit.endsWith('s')
          ? '1 ${unit.substring(0, unit.length - 1)}'
          : '$value $unit';

  bool _isDefault(SessionSettings d) {
    const s = SessionSettings.defaults;
    return d.playerIdleDays == s.playerIdleDays &&
        d.playerMaxAgeDays == s.playerMaxAgeDays &&
        d.adminIdleMinutes == s.adminIdleMinutes;
  }

  Widget _slider({
    required String label,
    required int value,
    required int min,
    required int max,
    required String unit,
    required ValueChanged<int> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label: ${_plural(value, unit)}',
          style: const TextStyle(color: Colors.white),
        ),
        Slider(
          value: value.toDouble(),
          min: min.toDouble(),
          max: max.toDouble(),
          divisions: max - min,
          label: _plural(value, unit),
          semanticFormatterCallback: (v) => _plural(v.round(), unit),
          onChanged: _saving ? null : (v) => onChanged(v.round()),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: StreamBuilder<SessionSettings>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load session settings: ${snapshot.error}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: AppTheme.neonCyan),
            );
          }

          final stored = snapshot.data!;
          // Take new stored values unless the admin has unsaved edits.
          if (_saved == null || !_dirty) _draft = stored;
          _saved = stored;
          final d = _draft!;
          const s = SessionSettings.defaults;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              const Text(
                'Choose when people are logged out automatically. '
                'They can always log out themselves from the menu.',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 14),
              _section(
                icon: Icons.sports_esports_rounded,
                color: AppTheme.neonCyan,
                title: 'Players (game app)',
                subtitle: 'Checked when the game opens. Players logged out '
                    'by these rules simply log in again.',
                children: [
                  _slider(
                    label: 'Log out after not opening the game for',
                    value: d.playerIdleDays,
                    min: SessionSettings.minPlayerIdleDays,
                    max: SessionSettings.maxPlayerIdleDays,
                    unit: 'days',
                    onChanged: (v) => _update(idle: v),
                  ),
                  _slider(
                    label: 'Always log out after login age of',
                    value: d.playerMaxAgeDays,
                    min: SessionSettings.minPlayerMaxAgeDays,
                    max: SessionSettings.maxPlayerMaxAgeDays,
                    unit: 'days',
                    onChanged: (v) => _update(maxAge: v),
                  ),
                ],
              ),
              _section(
                icon: Icons.admin_panel_settings_rounded,
                color: AppTheme.neonPink,
                title: 'Admins (this panel)',
                subtitle: 'Applies to every admin right away.',
                children: [
                  _slider(
                    label: 'Log out after no activity for',
                    value: d.adminIdleMinutes,
                    min: SessionSettings.minAdminIdleMinutes,
                    max: SessionSettings.maxAdminIdleMinutes,
                    unit: 'min',
                    onChanged: (v) => _update(admin: v),
                  ),
                ],
              ),
              // Reset only moves the sliders; nothing changes until SAVE.
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _saving || _isDefault(d)
                      ? null
                      : () => setState(() => _draft = SessionSettings(
                            playerIdleDays: s.playerIdleDays,
                            playerMaxAgeDays: s.playerMaxAgeDays,
                            adminIdleMinutes: s.adminIdleMinutes,
                          )),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.neonCyan,
                    side: const BorderSide(color: AppTheme.neonCyan),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('RESET TO DEFAULTS'),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Defaults: players ${s.playerIdleDays} days inactive / '
                '${s.playerMaxAgeDays} days max • admins '
                '${s.adminIdleMinutes} min',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white54, fontSize: 11),
              ),
              const SizedBox(height: 16),
              if (_dirty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'You have unsaved changes. Press SAVE to apply them.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.neonYellow, fontSize: 12),
                  ),
                ),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saving || !_dirty ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('SAVE'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
