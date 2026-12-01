// Home feed states: a full skeleton while the first page loads, wrapped in
// a pull-to-refresh — and no real cards until data arrives.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_application_1/pages/home_page.dart';
import 'package:flutter_application_1/widgets/confession_card.dart';
import 'package:flutter_application_1/widgets/skeleton_post_card.dart';

void main() {
  testWidgets('shows a full skeleton feed inside a pull-to-refresh', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: HomePage())),
    );
    await tester.pump();

    // Refresh lives under the search header — drag starts there.
    expect(find.byType(RefreshIndicator), findsOneWidget);
    expect(
      find.byType(SkeletonPostCard),
      findsAtLeastNWidgets(3),
      reason: 'skeletons fill the feed area down to the bottom',
    );
    expect(find.byType(ConfessionCard), findsNothing);

    // Flush ApiService's time-boxed path_provider probe (3s) and the HTTP
    // attempt it kicks off — both are best-effort in this test.
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 9));

    // Data could not arrive under the test HTTP stack, so the feed falls
    // back to the retry state rather than a bare spinner.
    expect(find.text('Try again'), findsOneWidget);
  });
}
