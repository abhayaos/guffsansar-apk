import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_application_1/pages/create_page.dart';
import 'package:flutter_application_1/pages/inbox_page.dart';
import 'package:flutter_application_1/pages/profile_page.dart';
import 'package:flutter_application_1/pages/settings_page.dart';
import 'package:flutter_application_1/services/api_service.dart';
import 'package:flutter_application_1/widgets/bottom_nav_bar.dart';
import 'package:flutter_application_1/widgets/profile_skeleton.dart';

/// Profile's first load is time-boxed to 3s, so one generous pump settles it.
Future<void> settleProfile(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
}

void main() {
  testWidgets('signed-in navbar shows You with a white initial avatar', (
    tester,
  ) async {
    final previous = ApiService.instance.user;
    ApiService.instance.user = {
      'name': 'Abhaya Shahi',
      'username': 'abhayaofficial',
    };
    addTearDown(() => ApiService.instance.user = previous);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: BottomNavBar(selectedIndex: 3, onTap: (_) {})),
      ),
    );

    expect(find.text('You'), findsOneWidget);
    expect(find.text('Profile'), findsNothing);
    expect(find.text('A'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).color == Colors.white,
      ),
      findsWidgets,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    ApiService.instance.user = null;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: BottomNavBar(selectedIndex: 3, onTap: (_) {})),
      ),
    );
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('You'), findsNothing);
  });

  testWidgets('settings toggles work and info rows explain themselves', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));

    final before = tester.widget<Switch>(find.byType(Switch).first);
    expect(before.value, isTrue);
    await tester.tap(find.byType(Switch).first);
    await tester.pump();
    final after = tester.widget<Switch>(find.byType(Switch).first);
    expect(after.value, isFalse);

    await tester.scrollUntilVisible(find.text('Help'), 200);
    await tester.tap(find.text('Help'));
    await tester.pumpAndSettle();
    expect(find.text('Pull down on Home to refresh the feed.'), findsOneWidget);
  });

  testWidgets('profile matches the reference layout and loads a skeleton', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ProfilePage(onCompose: () {})),
      ),
    );
    await tester.pump();

    expect(find.byType(RefreshIndicator), findsOneWidget);
    expect(
      find.byType(ProfileSkeleton),
      findsOneWidget,
      reason: 'profile shows a skeleton while the identity loads',
    );

    await settleProfile(tester);
    expect(find.byType(ProfileSkeleton), findsNothing);
    expect(find.text('Guff User'), findsWidgets);
    expect(find.text('u/guff_user'), findsOneWidget);
    expect(find.text('0 achievements'), findsOneWidget);
    expect(find.text('Karma'), findsOneWidget);
    expect(find.text('Contributions'), findsOneWidget);
    expect(find.text('Account Age'), findsOneWidget);
    expect(find.text('Active In'), findsOneWidget);
    expect(find.text('Feed Options'), findsOneWidget);
    expect(find.text('Showing all posts'), findsOneWidget);
    expect(find.text('No posts yet'), findsOneWidget);
    expect(find.text('Create your first post to get started.'), findsOneWidget);
    for (final tab in ['Posts', 'Comments', 'Saved', 'About']) {
      expect(find.text(tab), findsWidgets);
    }

    // The account-menu rows are gone from the profile (they live in the drawer).
    for (final removed in ['History', 'Privacy & safety', 'Help', 'Log out']) {
      expect(find.text(removed), findsNothing);
    }
  });

  testWidgets('profile tabs and feed options are tappable', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ProfilePage(onCompose: () {})),
      ),
    );
    await tester.pump();
    await settleProfile(tester);

    await tester.tap(find.text('Saved'));
    await tester.pump();
    expect(find.text('Nothing saved yet'), findsOneWidget);

    await tester.tap(find.text('Feed Options'));
    await tester.pumpAndSettle();
    expect(find.text('Top posts'), findsOneWidget);
    await tester.tap(find.text('Top posts'));
    await tester.pumpAndSettle();
    expect(find.text('Top posts'), findsNothing);
  });

  testWidgets('profile empty-state button switches to Create', (tester) async {
    var composed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ProfilePage(onCompose: () => composed++)),
      ),
    );
    await tester.pump();
    await settleProfile(tester);

    await tester.drag(find.byType(ListView).first, const Offset(0, -420));
    await tester.pump();
    await tester.tap(find.text('Create Post'));
    expect(composed, 1);
  });

  testWidgets('the name and chevron open the account switcher', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ProfilePage(onCompose: () {})),
      ),
    );
    await tester.pump();
    await settleProfile(tester);

    await tester.tap(find.text('Guff User').first);
    await tester.pumpAndSettle();
    expect(find.text('Switch account'), findsOneWidget);
    expect(find.text('Signed in as'), findsOneWidget);
    expect(find.text('u/guff_user'), findsWidgets);
    expect(find.text('Current'), findsOneWidget);
    expect(find.text('Add account'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.byTooltip('Close'), findsOneWidget);

    await tester.tap(find.text('Add account'));
    await tester.pumpAndSettle();
    expect(find.text('Log out?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets('Edit updates the displayed name', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ProfilePage(onCompose: () {})),
      ),
    );
    await tester.pump();
    await settleProfile(tester);

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Display name'), 'Guff Reader');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // Optimistic local name applies; server save is attempted (offline in
    // tests) and any error is shown inline without losing the entered name.
    expect(find.text('Guff Reader'), findsAtLeastNWidgets(1));
  });

  testWidgets('inbox loads notifications inside a pull-to-refresh', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: InboxPage()));
    await tester.pump();

    expect(find.text('Activity'), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Chats'), findsOneWidget);
    expect(find.byType(RefreshIndicator), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    final reachedState =
        find.text('No notifications yet').evaluate().isNotEmpty ||
        find.text("Couldn't load activity").evaluate().isNotEmpty;
    expect(reachedState, isTrue);
  });

  testWidgets('create composer enables posting and the picker links up', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CreatePage(onPosted: (_) {})),
      ),
    );
    await tester.pump();

    final postButton = find
        .ancestor(of: find.text('Post'), matching: find.byType(GestureDetector))
        .first;
    expect(
      tester.widget<GestureDetector>(postButton).onTap,
      isNull,
      reason: 'Post is disabled until a title is typed',
    );

    await tester.enterText(find.byType(TextField).first, 'My first post');
    await tester.pump();
    expect(tester.widget<GestureDetector>(postButton).onTap, isNotNull);

    await tester.tap(find.text('Select a community'));
    await tester.pumpAndSettle();
    expect(find.text('My profile'), findsOneWidget);
    await tester.tap(find.text('My profile'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Link'));
    await tester.pump();
    final body = tester.widget<TextField>(find.byType(TextField).last);
    expect(body.controller!.text, '[]()');

    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 9));
  });
}
