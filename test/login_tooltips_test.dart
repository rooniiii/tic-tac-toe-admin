import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neon_xo_admin/screen/admin_login_screen.dart';

void main() {
  testWidgets('admin login screen has tooltips on every control',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: AdminLoginScreen(onLoginSuccess: () {})),
    );

    for (final message in [
      'Enter the email of your admin account',
      'Enter your admin password',
      'Show password',
      'Send a password reset link to your admin email',
      'Log in to the admin dashboard',
    ]) {
      expect(find.byTooltip(message), findsOneWidget, reason: message);
    }
  });
}
