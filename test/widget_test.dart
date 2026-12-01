// Widget test for the Guff app startup flow:
// splash → (no saved session) → login screen.

import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/main.dart';

void main() {
  testWidgets('Splash shows app name, then login screen appears', (
    WidgetTester tester,
  ) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const MainApp());

    // The splash screen shows the app name first.
    expect(find.text('Guff Sansar'), findsOneWidget);

    // Let the 2-second splash timer fire and the transition finish.
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    // Fresh install → no saved session → the login screen is the root.
    expect(find.text('Hello World!'), findsNothing);
    expect(find.text('Guff Sansar'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Log In'), findsOneWidget);

    // Switching to the register screen from the login screen.
    await tester.tap(find.text('Sign up'));
    await tester.pumpAndSettle();
    expect(find.text('Create your account'), findsOneWidget);
    expect(find.text('Full name'), findsOneWidget);
  });
}
