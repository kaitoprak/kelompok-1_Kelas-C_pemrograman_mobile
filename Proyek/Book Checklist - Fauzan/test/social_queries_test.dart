import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_shelf/data/social_repository.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late FirestoreSocialRepository repository;

  Future<void> share(String owner, String id, int minute) =>
      firestore.collection('public_media').doc('${owner}_$id').set({
        'owner_id': owner,
        'type': 'book',
        'title': '$owner $id',
        'shared_at': Timestamp.fromDate(DateTime(2026, 1, 1, 0, minute)),
      });

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    repository = FirestoreSocialRepository(
      firestore,
      MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'me')),
    );
    for (final uid in ['me', 'bob', 'cara', 'dan']) {
      await firestore.collection('profiles').doc(uid).set({
        'uid': uid,
        'username': '${uid}_reads',
        'displayName': uid,
      });
    }
  });

  test('a public shelf is newest first and only that owner', () async {
    await share('bob', 'a', 1);
    await share('bob', 'c', 30);
    await share('bob', 'b', 10);
    await share('cara', 'x', 59);
    final shelf = await repository.publicShelf('bob');
    expect(shelf.map((e) => e.title), ['bob c', 'bob b', 'bob a']);
  });

  test('a public shelf returns the newest 100 when there are more', () async {
    for (var i = 0; i < 105; i++) {
      await firestore.collection('public_media').doc('bob_$i').set({
        'owner_id': 'bob',
        'type': 'book',
        'title': 'Book $i',
        'shared_at': Timestamp.fromMillisecondsSinceEpoch(1000000 + i),
      });
    }
    final shelf = await repository.publicShelf('bob');
    expect(shelf, hasLength(100));
    expect(shelf.first.title, 'Book 104');
    expect(shelf.last.title, 'Book 5');
  });

  test(
    'the feed shows the overall newest entries of followed people',
    () async {
      await repository.follow('bob');
      await repository.follow('cara');
      await share('bob', 'old', 1);
      await share('bob', 'new', 40);
      await share('cara', 'mid', 20);
      await share('cara', 'newest', 50);
      await share('dan', 'not-followed', 59);

      final feed = await repository.followingFeed(limit: 3);
      expect(feed.map((item) => item.entry.title), [
        'cara newest',
        'bob new',
        'cara mid',
      ]);
      expect(feed.first.owner.username, 'cara_reads');
    },
  );

  test('the feed is empty without follows', () async {
    await share('bob', 'a', 1);
    expect(await repository.followingFeed(), isEmpty);
  });
}
