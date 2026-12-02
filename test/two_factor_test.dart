import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_application_1/pages/two_factor_page.dart';
import 'package:flutter_application_1/pages/verify_two_factor_page.dart';
import 'package:flutter_application_1/services/api_service.dart';
import 'package:flutter_application_1/widgets/auth_fields.dart';

void main() {
  testWidgets('verify-two-factor requires a 6-digit code', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: VerifyTwoFactorPage(challenge: 'test-challenge')),
    );

    expect(find.text('Two-factor authentication'), findsOneWidget);
    expect(find.text('Use a backup code instead'), findsOneWidget);

    // Too short → inline validation, no request fired.
    await tester.enterText(find.byType(TextFormField), '123');
    await tester.tap(find.widgetWithText(AuthButton, 'Verify'));
    await tester.pump();
    expect(find.text('Enter the 6-digit code'), findsOneWidget);
  });

  testWidgets('verify-two-factor can switch to backup-code mode', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: VerifyTwoFactorPage(challenge: 'test-challenge')),
    );

    await tester.tap(find.text('Use a backup code instead'));
    await tester.pump();

    expect(find.text('Use authenticator code instead'), findsOneWidget);
    expect(find.widgetWithText(AuthButton, 'Verify backup code'), findsOneWidget);

    // Empty backup code → inline validation, no request fired.
    await tester.tap(find.widgetWithText(AuthButton, 'Verify backup code'));
    await tester.pump();
    expect(find.text('Enter a backup code'), findsOneWidget);
  });

  testWidgets('two-factor settings shows off state and setup entry', (
    tester,
  ) async {
    final previous = ApiService.instance.user;
    ApiService.instance.user = null; // signed-out shape; network is absent
    addTearDown(() => ApiService.instance.user = previous);

    await tester.pumpWidget(const MaterialApp(home: TwoFactorPage()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4)); // let _load settle offline

    expect(find.text('Two-factor authentication'), findsOneWidget);
    expect(find.text('Two-factor authentication is off'), findsOneWidget);
    expect(find.text('Set up two-factor authentication'), findsOneWidget);
    expect(find.text('Two-factor authentication is on'), findsNothing);
  });

  testWidgets('two-factor settings reflects enabled server state', (tester) async {
    final previous = ApiService.instance.user;
    ApiService.instance.user = {'totpEnabled': true};
    addTearDown(() => ApiService.instance.user = previous);

    await tester.pumpWidget(const MaterialApp(home: TwoFactorPage()));
    await tester.pump(); // first frame
    await tester.pump(const Duration(seconds: 4)); // let _load settle offline

    expect(find.text('Two-factor authentication is on'), findsOneWidget);
    expect(find.text('Turn off two-factor authentication'), findsWidgets);
  });
}

