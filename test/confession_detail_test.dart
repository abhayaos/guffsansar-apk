// Detail page smoke test: the feed copy renders immediately (the network
// refresh is best-effort and its failure is swallowed by design).

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_application_1/models/confession.dart';
import 'package:flutter_application_1/pages/confession_detail_page.dart';
import 'package:flutter_application_1/services/api_service.dart';
import 'package:flutter_application_1/widgets/lucide_icons.dart';

void main() {
  testWidgets('renders content, vote bar and comments', (tester) async {
    final post = Confession.fromJson({
      '_id': '6b08582c8512cc2482d23e9c',
      'shortId': 'p4rxbn0u7r',
      'title': 'A title that only appears once',
      'text': 'Body text with **bold** inside.',
      'category': 'love',
      'tags': ['Discussion'],
      'anonymousName': 'Timo Black',
      'likes': 79,
      'views': 15,
      'comments': [
        {
          '_id': 'c1',
          'text': 'A comment body',
          'createdAt': '2026-11-27T10:00:00.000Z',
          'isAuthor': false,
          'authorName': 'Rita',
          'isAdmin': false,
          'likes': 4,
          'liked': false,
          'disliked': false,
        },
      ],
      'createdAt': '2026-11-26T16:02:52.196Z',
      'liked': false,
      'disliked': false,
      'mine': false,
    });

    await tester.pumpWidget(
      MaterialApp(home: ConfessionDetailPage(post: post)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    // Flush ApiService's time-boxed path_provider probe (3s) and the HTTP
    // call it kicks off afterwards — both are best-effort here.
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 9));

    expect(find.text('r/guffsansar'), findsOneWidget);
    expect(find.textContaining('u/Timo Black ·'), findsOneWidget);
    expect(find.text('Join'), findsOneWidget);
    expect(find.text('A title that only appears once'), findsOneWidget);
    expect(find.textContaining('Timo Black'), findsWidgets);
    expect(find.byTooltip('Comments'), findsOneWidget);
    expect(find.textContaining('Join the conversation'), findsWidgets);
    expect(find.text('Rita'), findsOneWidget);
    expect(find.text('T'), findsOneWidget, reason: 'poster initial avatar');
    expect(find.text('R'), findsOneWidget, reason: 'commenter initial avatar');
    expect(find.byIcon(Icons.chat_bubble_rounded), findsNothing);
    expect(find.text('A comment body'), findsOneWidget);
    expect(find.text('79'), findsOneWidget, reason: 'like count in vote bar');
    expect(find.byType(TextField), findsOneWidget, reason: 'composer');
    expect(find.byTooltip('Close'), findsOneWidget);
    expect(find.byTooltip('Search'), findsOneWidget);
    expect(find.byTooltip('Sort'), findsOneWidget);
  });

  testWidgets('shows the empty-comments state', (tester) async {
    final post = Confession.fromJson({
      '_id': 'abc',
      'shortId': 'xyz',
      'text': 'Lonely confession',
      'anonymousName': 'Ghost',
      'comments': <dynamic>[],
    });

    await tester.pumpWidget(
      MaterialApp(home: ConfessionDetailPage(post: post)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 9));

    expect(find.byTooltip('Comments'), findsOneWidget);
    expect(find.textContaining('No comments yet'), findsOneWidget);
  });

  testWidgets('comment input opens a full-screen editor that keeps drafts', (
    tester,
  ) async {
    final post = Confession.fromJson({
      '_id': 'abc',
      'shortId': 'xyz',
      'title': 'A thread',
      'text': 'Body',
      'anonymousName': 'Ghost',
      'comments': <dynamic>[],
    });
    await tester.pumpWidget(
      MaterialApp(home: ConfessionDetailPage(post: post)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));

    await tester.tap(find.byTooltip('Full screen'));
    await tester.pumpAndSettle();
    expect(find.text('Write a comment'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'A longer draft');
    await tester.tap(find.byTooltip('Close').first);
    await tester.pumpAndSettle();

    final composer = tester.widget<TextField>(find.byType(TextField).first);
    expect(composer.controller!.text, 'A longer draft');
  });

  testWidgets('Join asks a signed-out user to log in', (tester) async {
    final previous = ApiService.instance.user;
    ApiService.instance.user = null;
    addTearDown(() => ApiService.instance.user = previous);

    final post = Confession.fromJson({
      '_id': 'abc',
      'shortId': 'xyz',
      'title': 'Join thread',
      'text': 'Body',
      'anonymousName': 'Ghost',
      'communityName': 'testcommunity',
      'comments': <dynamic>[],
    });
    await tester.pumpWidget(
      MaterialApp(home: ConfessionDetailPage(post: post)),
    );
    await tester.pump(const Duration(seconds: 4));

    expect(find.text('Join'), findsOneWidget);
    await tester.tap(find.text('Join'));
    await tester.pump();
    expect(find.text('Log in to join.'), findsOneWidget);
  });

  testWidgets('a liked post opens liked, and the more menu can copy text', (
    tester,
  ) async {
    final post = Confession.fromJson({
      '_id': 'abc',
      'shortId': 'xyz',
      'title': 'Liked thread',
      'text': 'Remembered body',
      'anonymousName': 'Ghost',
      'likes': 42,
      'comments': <dynamic>[],
      'liked': true,
    });
    await tester.pumpWidget(
      MaterialApp(home: ConfessionDetailPage(post: post)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));

    final arrow = tester.widget<ArrowUpIcon>(
      find.byWidgetPredicate((widget) => widget is ArrowUpIcon).first,
    );
    expect(arrow.color, const Color(0xFFF26A1B));

    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    expect(find.text('Copy text'), findsOneWidget);
  });
}
