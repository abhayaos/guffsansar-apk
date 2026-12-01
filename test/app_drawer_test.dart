import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_application_1/widgets/app_drawer.dart';

Widget _harness(GlobalKey<ScaffoldState> key, ValueChanged<int> onSelect) {
  return MaterialApp(
    home: Scaffold(
      key: key,
      drawer: AppDrawer(
        selectedIndex: 0,
        onSelect: onSelect,
        onCommunity: (_) {},
      ),
    ),
  );
}

Future<void> _open(WidgetTester tester, GlobalKey<ScaffoldState> key) async {
  key.currentState!.openDrawer();
  await tester.pumpAndSettle();
  // The drawer's community fetch has a 3s path-provider probe; flush it.
  await tester.pump(const Duration(seconds: 4));
  await tester.pump();
}

void main() {
  testWidgets('drawer is Guff-branded with Reddit-style sections', (
    tester,
  ) async {
    final key = GlobalKey<ScaffoldState>();
    await tester.pumpWidget(_harness(key, (_) {}));
    await _open(tester, key);

    expect(find.text('Guff Sansar'), findsOneWidget);
    for (final title in [
      'Guff Pro',
      'Resources',
      'Your Communities',
      'Viral now',
      'About',
      'Guff Premium',
      'Guff Rules',
      'Privacy policy',
      'User agreement',
      'Acknowledgements',
    ]) {
      expect(
        find.text(title),
        findsOneWidget,
        reason: '$title is in the drawer',
      );
    }
    expect(find.textContaining('Reddit'), findsNothing);
    expect(find.byIcon(Icons.chevron_right), findsNWidgets(4));
  });

  testWidgets('a section folds away and reopens', (tester) async {
    final key = GlobalKey<ScaffoldState>();
    await tester.pumpWidget(_harness(key, (_) {}));
    await _open(tester, key);

    expect(find.text('Guff Premium'), findsOneWidget);
    await tester.tap(find.text('Resources'));
    await tester.pumpAndSettle();
    expect(find.text('Guff Premium'), findsNothing);

    await tester.tap(find.text('Resources'));
    await tester.pumpAndSettle();
    expect(find.text('Guff Premium'), findsOneWidget);
  });

  testWidgets('tab rows switch the page and close the drawer', (tester) async {
    final key = GlobalKey<ScaffoldState>();
    final selected = <int>[];
    await tester.pumpWidget(_harness(key, selected.add));
    await _open(tester, key);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(selected, [3]);
    expect(find.byType(AppDrawer), findsNothing);
  });

  testWidgets(
    'informational rows explain themselves instead of doing nothing',
    (tester) async {
      final key = GlobalKey<ScaffoldState>();
      await tester.pumpWidget(_harness(key, (_) {}));
      await _open(tester, key);

      await tester.ensureVisible(find.text('Guff Rules'));
      await tester.tap(find.text('Guff Rules'));
      await tester.pumpAndSettle();
      expect(
        find.text('Available on Guff Sansar.'),
        findsOneWidget,
        reason: 'tapping a section row shows its detail sheet',
      );
    },
  );
}
