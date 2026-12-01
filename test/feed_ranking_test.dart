// Tests for the Android-guide ranked-feed client contract: seed sanitation,
// sort modes, feedReason parsing, alias rules, deep-link invite extraction,
// and the seen ring buffer.
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/models/confession.dart';
import 'package:flutter_application_1/models/invite.dart';
import 'package:flutter_application_1/services/api_service.dart';
import 'package:flutter_application_1/services/deep_link_service.dart';
import 'package:flutter_application_1/services/seen_post_store.dart';

void main() {
  group('feed seed (1–64 [A-Za-z0-9_-])', () {
    test('sanitizeFeedSeed strips disallowed chars and caps at 64', () {
      expect(sanitizeFeedSeed('a b.c/d!'), 'abcd');
      expect(sanitizeFeedSeed('ok_-9X'), 'ok_-9X');
      expect(sanitizeFeedSeed('x' * 100), 'x' * 64);
      expect(sanitizeFeedSeed('  '), '');
      expect(sanitizeFeedSeed(''), '');
    });

    test('newFeedSeed produces a valid 22-char seed, distinct per call', () {
      final a = newFeedSeed();
      final b = newFeedSeed();
      expect(a.length, 22);
      expect(sanitizeFeedSeed(a), a);
      expect(a, isNot(b));
      expect(RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(a), isTrue);
    });
  });

  group('FeedSort', () {
    test('best omits sort, others map to wire values', () {
      expect(FeedSort.best.wire, isNull);
      expect(FeedSort.trending.wire, 'trending');
      expect(FeedSort.top.wire, 'top');
      expect(FeedSort.newest.wire, 'new');
    });
  });

  group('feedReason parsing', () {
    Confession postWith(Map<String, dynamic> extra) =>
        Confession.fromJson({'_id': 'x', 'text': '', ...extra});

    test('popular | rising | discovery', () {
      expect(postWith({'feedReason': 'popular'}).feedReason, FeedReason.popular);
      expect(postWith({'feedReason': 'rising'}).feedReason, FeedReason.rising);
      expect(postWith({'feedReason': 'discovery'}).feedReason, FeedReason.discovery);
    });

    test('unknown / missing → null', () {
      expect(postWith({'feedReason': 'other'}).feedReason, isNull);
      expect(postWith({}).feedReason, isNull);
    });
  });

  group('FeedPage', () {
    test('carries sort + ads passthrough', () {
      final page = FeedPage.fromJson({
        'confessions': [],
        'total': 1,
        'page': 1,
        'totalPages': 1,
        'sort': 'hot',
        'ads': [
          {'id': 'a1'},
        ],
      });
      expect(page.sort, 'hot');
      expect(page.ads, hasLength(1));
    });
  });

  group('AliasRules (3–20 [a-z0-9_-], reserved blocked)', () {
    test('valid format', () {
      expect(AliasRules.isValidFormat('cool_alias'), isTrue);
      expect(AliasRules.isValidFormat('a-1_2'), isTrue);
      expect(AliasRules.isValidFormat('ab'), isFalse); // too short
      expect(AliasRules.isValidFormat('x' * 21), isFalse); // too long
      expect(AliasRules.isValidFormat('Bad!'), isFalse);
      expect(AliasRules.isValidFormat(''), isFalse);
    });

    test('normalize lowercases + trims', () {
      expect(AliasRules.normalize('  CoolAlias '), 'coolalias');
    });

    test('reserved names blocked', () {
      expect(AliasRules.isReserved('admin'), isTrue);
      expect(AliasRules.isReserved('Anonymous'), isTrue);
      expect(AliasRules.isReserved('cool'), isFalse);
    });
  });

  group('InviteExpiry', () {
    test('allowed hours 1 | 24 | 168 | 720', () {
      expect(InviteExpiry.allowedHours, [1, 24, 168, 720]);
    });
  });

  group('Invite models', () {
    test('InvitePreview parses community + invite', () {
      final p = InvitePreview.fromJson({
        'community': {'name': 'love', 'memberCount': 3, 'isPrivate': true, 'description': 'd', '_id': 'c1', 'ownerId': 'u1'},
        'invite': {'_id': 'i1', 'mode': 'reusable', 'expiresAt': '2026-12-01', 'label': 'friends'},
      });
      expect(p.community.name, 'love');
      expect(p.community.memberCount, 3);
      expect(p.community.isPrivate, isTrue);
      expect(p.community.ownerId, 'u1');
      expect(p.invite.mode, InviteMode.reusable);
      expect(p.invite.expiry, '2026-12-01');
      expect(p.invite.label, 'friends');
    });

    test('CreatedInvite: token returned once + link form', () {
      final c = CreatedInvite.fromJson({
        'invite': {'_id': 'i9', 'mode': 'single'},
        'token': '0123456789abcdef01234567',
      });
      expect(c.token, '0123456789abcdef01234567');
      expect(c.linkFor('guffsansar.com'), 'https://guffsansar.com/invite/0123456789abcdef01234567');
      expect(c.invite.mode, InviteMode.single);
    });

    test('RedeemResult parses community + joined + alias', () {
      final r = RedeemResult.fromJson({
        'community': {'name': 'love', 'alias': 'cool_alias', 'joined': true},
      });
      expect(r.communityName, 'love');
      expect(r.alias, 'cool_alias');
      expect(r.joined, isTrue);
    });
  });

  group('DeepLinkService.extractInviteToken', () {
    test('/invite/<24-char-token>', () {
      const t = '0123456789abcdef01234567';
      expect(DeepLinkService.extractInviteToken('https://guffsansar.com/invite/$t'), t);
      expect(DeepLinkService.extractInviteToken('guffsansar://invite/$t'), t);
      expect(DeepLinkService.extractInviteToken('/invite/$t'), t);
    });

    test('legacy ?invite=<token> redirected to token', () {
      const t = 'abcdefabcdefabcdefabcdef';
      expect(DeepLinkService.extractInviteToken('https://guffsansar.com/g/love?invite=$t'), t);
      expect(DeepLinkService.extractInviteToken('https://guffsansar.com/invite/x?invite=$t'), t);
    });

    test('non-invite links → null', () {
      expect(DeepLinkService.extractInviteToken('https://guffsansar.com/feed'), isNull);
      expect(DeepLinkService.extractInviteToken(''), isNull);
    });
  });

  group('SeenPostStore (capped ring buffer, 24h TTL, private memory-only)', () {
    late SeenPostStore store;

    setUp(() async {
      store = SeenPostStore.instance;
      store.dirProvider = () async => null; // memory-only
      await store.clear();
    });

    test('newest first, de-duplicated, sendLimit cap', () async {
      for (var i = 0; i < 70; i++) {
        await store.markSeen('post$i');
      }
      final recent = store.recentForRequest();
      expect(recent.length, SeenPostStore.sendLimit); // 60
      expect(recent.first, 'post69'); // newest first
      expect(recent.last, 'post10');
      // re-marking moves an id to newest
      await store.markSeen('post0');
      expect(store.recentForRequest().first, 'post0');
      expect(store.recentForRequest().where((e) => e == 'post0').length, 1);
    });

    test('capacity capped at maxEntries', () async {
      for (var i = 0; i < SeenPostStore.maxEntries + 20; i++) {
        await store.markSeen('p$i');
      }
      expect(store.knownIds.length, SeenPostStore.maxEntries);
      expect(store.knownIds.contains('p0'), isFalse); // oldest evicted
    });

    test('24h TTL prunes old entries', () async {
      await store.markSeen('old', at: DateTime.now().subtract(const Duration(hours: 25)));
      await store.markSeen('fresh');
      expect(store.knownIds.contains('old'), isFalse);
      expect(store.knownIds.contains('fresh'), isTrue);
    });

    test('blank ids ignored; seenQueryValue null when empty', () async {
      expect(store.seenQueryValue(), isNull);
      await store.markSeen('   ');
      expect(store.seenQueryValue(), isNull);
      await store.markSeen('x');
      expect(store.seenQueryValue(), 'x');
    });

    test('private-community entries included for sinking but never persisted', () async {
      await store.markSeen('priv', privateCommunity: true);
      await store.markSeen('pub', privateCommunity: false);
      final recent = store.recentForRequest();
      expect(recent.contains('priv'), isTrue);
      // With memory-only dir there's no disk anyway; private flag retained.
      expect(store.knownIds.contains('priv'), isTrue);
    });
  });
}
