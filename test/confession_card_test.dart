// Feed card contract: the home feed shows WHERE a post lives (community),
// never WHO wrote it — matching the web feed.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_application_1/models/confession.dart';
import 'package:flutter_application_1/widgets/confession_card.dart';
import 'package:flutter_application_1/widgets/lucide_icons.dart';

void main() {
  testWidgets('shows the community name, never the poster', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ConfessionCard(post: _post('nepalsocial'))),
      ),
    );

    expect(find.text('r/nepalsocial'), findsOneWidget);
    expect(find.text('Secret Person'), findsNothing);
    expect(find.text('A title that only appears once'), findsOneWidget);
    expect(find.text('Body text for the feed card'), findsOneWidget);
  });

  testWidgets('falls back to the default community when empty', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ConfessionCard(post: _post(''))),
      ),
    );

    expect(find.text('r/guffsansar'), findsOneWidget);
    expect(find.text('Secret Person'), findsNothing);
  });

  testWidgets('post avatar shows the poster capital initial on white', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ConfessionCard(post: _post('nepalsocial'))),
      ),
    );

    expect(find.text('S'), findsOneWidget);
    final avatar = tester.widget<Container>(
      find.ancestor(of: find.text('S'), matching: find.byType(Container)),
    );
    final decoration = avatar.decoration as BoxDecoration;
    expect(decoration.color, Colors.white);
    expect(decoration.shape, BoxShape.circle);
  });

  testWidgets('vote, comment and share actions fire without opening the post', (
    tester,
  ) async {
    var opened = 0;
    final votes = <int>[];
    var comments = 0;
    var shares = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConfessionCard(
            post: _post('nepalsocial'),
            onTap: () => opened++,
            onVote: votes.add,
            onComment: () => comments++,
            onShare: () => shares++,
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Upvote'));
    await tester.tap(find.byTooltip('Downvote'));
    await tester.tap(find.byTooltip('Comments'));
    await tester.tap(find.byTooltip('Share'));
    await tester.pump();

    expect(votes, [1, -1]);
    expect(comments, 1);
    expect(shares, 1);
    expect(opened, 0, reason: 'action taps do not open the detail page');
  });

  testWidgets('the vote control uses the Reddit arrow glyphs', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ConfessionCard(post: _post('nepalsocial'))),
      ),
    );

    expect(find.byType(ArrowUpIcon), findsOneWidget);
    expect(find.byType(ArrowDownIcon), findsOneWidget);
    expect(find.byIcon(Icons.thumb_up), findsNothing);
    expect(find.byIcon(Icons.thumb_down), findsNothing);
  });

  testWidgets('the comment action is a circle, not a pill', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ConfessionCard(post: _post('nepalsocial'))),
      ),
    );

    expect(find.byType(MessageCircleIcon), findsOneWidget);

    final containers = tester.widgetList<Container>(
      find.ancestor(
        of: find.byType(MessageCircleIcon),
        matching: find.byType(Container),
      ),
    );
    final round = containers.any(
      (c) =>
          c.decoration is BoxDecoration &&
          (c.decoration as BoxDecoration).shape == BoxShape.circle,
    );
    expect(round, isTrue, reason: 'icon sits inside a circular outline');
  });

  testWidgets('clips long bodies so the feed stays scannable', (tester) async {
    final post = _post('nepalsocial');
    post.text = List.filled(80, 'word').join(' ');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ConfessionCard(post: post)),
      ),
    );

    final body = tester.widget<Text>(find.text(post.text));
    expect(body.maxLines, 3);
    expect(body.overflow, TextOverflow.ellipsis);
  });
}

Confession _post(String community) => Confession.fromJson({
  '_id': '6b08582c8512cc2482d23e9c',
  'shortId': 'p4rxbn0u7r',
  'title': 'A title that only appears once',
  'text': 'Body text for the feed card',
  'category': 'love',
  'communityName': community,
  'anonymousName': 'Secret Person',
  'likes': 79,
  'views': 15,
  'comments': <dynamic>[],
  'createdAt': '2026-11-26T16:02:52.196Z',
});
