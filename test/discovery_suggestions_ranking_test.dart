import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/features/discovery/models/user_suggestion_model.dart';
import 'package:postgram/features/discovery/repositories/discovery_ranking.dart';

UserSuggestionModel _u(String id, {int followers = 0}) => UserSuggestionModel(
      id: id,
      name: id,
      username: id,
      connectionCount: followers,
    );

void main() {
  group('rankSuggestions — exclusion', () {
    final candidates = [
      SuggestionCandidate(uid: 'me', model: _u('me'), followers: 100),
      SuggestionCandidate(
        uid: 'followed',
        model: _u('followed'),
        mutualCount: 9, // highest mutual — must STILL be excluded
        followers: 50,
      ),
      SuggestionCandidate(
        uid: 'requested',
        model: _u('requested'),
        interestOverlap: 3,
        followers: 10,
      ),
      SuggestionCandidate(uid: 'blocked', model: _u('blocked'), followers: 999),
      SuggestionCandidate(
        uid: 'bob',
        model: _u('bob'),
        mutualCount: 2,
        followers: 40,
      ),
    ];

    final result = rankSuggestions(
      candidates: candidates,
      excludeUids: const {'me', 'followed', 'requested', 'blocked'},
      limit: 10,
      interestName: (id) => id,
    );
    final ids = result.map((e) => e.id).toList();

    test('drops self, already-followed, pending-request, blocked', () {
      expect(ids, isNot(contains('me')));
      expect(ids, isNot(contains('followed')));
      expect(ids, isNot(contains('requested')));
      expect(ids, isNot(contains('blocked')));
    });

    test('exclusion takes precedence over ranking (followed had top mutual)', () {
      expect(ids, ['bob']);
    });
  });

  group('rankSuggestions — reasons + order', () {
    final result = rankSuggestions(
      candidates: [
        SuggestionCandidate(
          uid: 'dave',
          model: _u('dave', followers: 999),
          followers: 999,
        ),
        SuggestionCandidate(
          uid: 'carol',
          model: _u('carol', followers: 10),
          interestOverlap: 1,
          sharedInterestId: 'music',
          followers: 10,
        ),
        SuggestionCandidate(
          uid: 'bob',
          model: _u('bob', followers: 50),
          mutualCount: 2,
          followers: 50,
        ),
      ],
      excludeUids: const {'me'},
      limit: 10,
      interestName: (id) => id == 'music' ? 'Music' : null,
    );

    test('orders mutuals > interest > popularity', () {
      expect(result.map((e) => e.id).toList(), ['bob', 'carol', 'dave']);
    });

    test('mutual candidate shows mutual reason', () {
      final bob = result.firstWhere((e) => e.id == 'bob');
      expect(bob.reason, SuggestionReason.mutualFriends);
      expect(bob.reasonLabel, contains('2 people you follow'));
    });

    test('interest candidate shows shared-interest reason with topic name', () {
      final carol = result.firstWhere((e) => e.id == 'carol');
      expect(carol.reason, SuggestionReason.sharedInterest);
      expect(carol.reasonLabel, 'Also into Music');
      expect(carol.matchReasonLabel, 'Also into Music');
    });

    test('popular-only candidate shows popular reason', () {
      final dave = result.firstWhere((e) => e.id == 'dave');
      expect(dave.reason, SuggestionReason.popular);
      expect(dave.reasonLabel, 'Popular on Postgram');
    });
  });

  group('rankSuggestions — follower count (field-mismatch fix)', () {
    test('connectionCount reads followersCount and formats compactly', () {
      final m = UserSuggestionModel.fromMap({
        'id': 'x',
        'username': 'x',
        'displayName': 'X',
        'followersCount': 1200,
      });
      expect(m.connectionCount, 1200);
      expect(m.followersLabel, '1.2K');
    });
  });

  test('limit caps the result size', () {
    final many = List.generate(
      15,
      (i) => SuggestionCandidate(
        uid: 'u$i',
        model: _u('u$i'),
        mutualCount: 15 - i,
      ),
    );
    final result = rankSuggestions(
      candidates: many,
      excludeUids: const {},
      limit: 5,
      interestName: (id) => id,
    );
    expect(result.length, 5);
  });
}
