// Parsing tests for the feed/detail payloads the backend actually returns.
// Fixtures are trimmed copies of live `/feed` and `/confession/:id` JSON —
// if the server's shape drifts, these fail before the UI does.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_application_1/models/confession.dart';
import 'package:flutter_application_1/util/bold_text.dart';
import 'package:flutter_application_1/util/timeago.dart';

void main() {
  group('Confession.fromJson', () {
    test('parses a feed post', () {
      final post = Confession.fromJson(_feedPost);

      expect(post.id, '6b08582c8512cc2482d23e9c');
      expect(post.shortId, 'p4rxbn0u7r');
      expect(post.linkId, 'p4rxbn0u7r', reason: 'short id is the link form');
      expect(post.title, 'Today blog : Debt repayment');
      expect(post.category, 'love');
      expect(post.tags, ['Discussion']);
      expect(post.anonymousName, 'Timo Black');
      expect(post.likes, 79);
      expect(post.views, 15);
      expect(post.comments, hasLength(2));
      expect(post.liked, isFalse);
      expect(post.disliked, isFalse);
      expect(post.mine, isFalse);
      expect(post.createdAt, isNotNull);
      expect(post.isAd, isFalse);
    });

    test('tolerates missing optional fields', () {
      final post = Confession.fromJson({'_id': 'x', 'text': ''});

      expect(post.shortId, '');
      expect(post.linkId, 'x', reason: 'falls back to the _id');
      expect(post.title, isNull);
      expect(post.tags, isEmpty);
      expect(post.comments, isEmpty);
      expect(post.likes, 0);
      expect(post.anonymousName, 'Anonymous');
    });

    test('parses comments with viewer flags and name fallback', () {
      final post = Confession.fromJson(_feedPost);
      final named = post.comments[0];
      final anonymous = post.comments[1];

      expect(named.displayName, 'Rita');
      expect(named.isAuthor, isTrue);
      expect(named.isAdmin, isFalse);
      expect(named.liked, isTrue);
      expect(named.likes, 4);

      expect(anonymous.displayName, 'Anonymous');
      expect(anonymous.isAdmin, isTrue);
      expect(anonymous.authorName, isNull);
    });
  });

  group('FeedPage.fromJson', () {
    test('parses a page envelope', () {
      final page = FeedPage.fromJson({
        'confessions': [_feedPost],
        'total': 227,
        'page': 2,
        'totalPages': 76,
        'sort': 'hot',
        'ads': <dynamic>[],
      });

      expect(page.posts, hasLength(1));
      expect(page.total, 227);
      expect(page.page, 2);
      expect(page.totalPages, 76);
    });

    test('survives an error body without throwing', () {
      final page = FeedPage.fromJson({'status': 'error'});

      expect(page.posts, isEmpty);
      expect(page.page, 1);
      expect(page.totalPages, 1);
    });
  });

  group('boldText', () {
    test('emphasises segments between ** markers', () {
      const base = TextStyle(fontSize: 14, color: Color(0xFFD7DBE0));
      final span = boldText('plain **bold** tail', base);

      final children = span.children!.cast<TextSpan>();
      expect(children, hasLength(3));
      expect(children[0].text, 'plain ');
      expect(children[1].text, 'bold');
      expect(children[2].text, ' tail');
      expect(children[1].style!.fontWeight, FontWeight.w700);
      expect(children[0].style!.fontWeight, isNot(FontWeight.w700));
    });

    test('returns the plain text when there is no marker', () {
      const base = TextStyle(fontSize: 14);
      expect(boldText('no markers', base).toPlainText(), 'no markers');
    });
  });

  group('timeAgo', () {
    test('uses compact buckets', () {
      final now = DateTime.now().toUtc();

      expect(timeAgo(null), '');
      expect(timeAgo(now.subtract(const Duration(seconds: 5))), 'just now');
      expect(timeAgo(now.subtract(const Duration(minutes: 7))), '7m');
      expect(timeAgo(now.subtract(const Duration(hours: 5))), '5h');
      expect(timeAgo(now.subtract(const Duration(days: 3))), '3d');
      expect(
        timeAgo(DateTime.utc(2026, 11, 1)),
        '1 Nov',
        reason: 'older than a week falls back to a date',
      );
    });
  });
}

/// Trimmed copy of a live `GET /feed` item.
const Map<String, dynamic> _feedPost = {
  '_id': '6b08582c8512cc2482d23e9c',
  'shortId': 'p4rxbn0u7r',
  'title': 'Today blog : Debt repayment',
  'text': 'One of the most important decisions in debt management.',
  'category': 'love',
  'tags': ['Discussion'],
  'communityName': '',
  'anonymousName': 'Timo Black',
  'collegeId': null,
  'likes': 79,
  'isPremium': false,
  'isAd': false,
  'views': 15,
  'comments': [
    {
      '_id': 'c1',
      'text': 'Same here!',
      'createdAt': '2026-11-27T10:00:00.000Z',
      'parentId': null,
      'isAuthor': true,
      'authorName': 'Rita',
      'isAdmin': false,
      'likes': 4,
      'liked': true,
      'disliked': false,
    },
    {
      '_id': 'c2',
      'text': 'Mods please pin this',
      'createdAt': '2026-11-27T11:00:00.000Z',
      'parentId': null,
      'isAuthor': false,
      'authorName': null,
      'isAdmin': true,
      'likes': 0,
      'liked': false,
      'disliked': false,
    },
  ],
  'createdAt': '2026-11-26T16:02:52.196Z',
  'liked': false,
  'disliked': false,
  'mine': false,
};
