import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_application_1/pages/edit_profile_page.dart';
import 'package:flutter_application_1/pages/profile_page.dart';
import 'package:flutter_application_1/util/app_theme.dart';

void main() {
  testWidgets('profile renders in LIGHT mode without errors', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: ProfilePage(onCompose: () {})),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 4)); // settle _reload offline

    // No layout/overflow exceptions thrown.
    expect(tester.takeException(), isNull);
    // Key identity + structure present.
    expect(find.text('Guff User'), findsWidgets);
    expect(find.text('Karma'), findsOneWidget);
    expect(find.text('Contributions'), findsOneWidget);
    expect(find.text('Account Age'), findsOneWidget);
    expect(find.text('Active In'), findsOneWidget);
    expect(find.text('Posts'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Create'), findsOneWidget);
    expect(find.text('Feed Options'), findsOneWidget);
  });

  testWidgets('edit profile renders in LIGHT mode', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const EditProfilePage(initialName: 'A', initialUsername: 'a_user'),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Edit profile'), findsOneWidget);
    expect(find.text('Display name'), findsWidgets);
    expect(find.text('Username'), findsWidgets);
  });
}
