import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quizlet/repositories/player_repository.dart';
import 'package:quizlet/data/local/player_store.dart';

class OfflineFirestore extends Mock implements FirebaseFirestore {}

class MockPlayerStore extends Mock implements PlayerStore {}

const member = LocalPlayer(uid: 'me', isGuest: false, email: 'me@example.com');

void main() {
  late FakeFirebaseFirestore db;
  late MockPlayerStore local;
  late PlayerRepository repository;

  setUpAll(() => registerFallbackValue(member));

  setUp(() {
    db = FakeFirebaseFirestore();
    local = MockPlayerStore();
    repository = PlayerRepository(local: local, db: db);
    when(() => local.save(any())).thenAnswer((_) async {});
    when(() => local.queuedNickname('me')).thenAnswer((_) async => null);
    when(
      () => local.setNickname(any(), any(), queued: any(named: 'queued')),
    ).thenAnswer((_) async {});
  });

  group('open', () {
    test('uses the nickname saved on the phone', () async {
      when(
        () => local.load('me'),
      ).thenAnswer((_) async => member.withNickname('Saved'));

      final player = await repository.open(member);

      expect(player.displayName, 'Saved');
      verify(() => local.save(player)).called(1);
    });

    test('saves a new player without a nickname', () async {
      when(() => local.load('me')).thenAnswer((_) async => null);

      final player = await repository.open(member);

      expect(player.displayName, isNull);
      expect(player.email, 'me@example.com');
    });
  });

  group('reserveNickname', () {
    test('claims a free nickname', () async {
      expect(await repository.reserveNickname('me', 'Champion'), isTrue);

      expect((await db.doc('nicknames/n_champion').get())['uid'], 'me');
      expect((await db.doc('players/me').get())['nickname'], 'Champion');
    });

    test('refuses a nickname another player has, ignoring case', () async {
      await repository.reserveNickname('other', 'Champion');

      expect(await repository.reserveNickname('me', 'CHAMPION'), isFalse);
      expect((await db.doc('players/me').get()).exists, isFalse);
    });

    test('releases the old nickname when renaming', () async {
      await repository.reserveNickname('me', 'Old');
      await repository.reserveNickname('me', 'New');

      expect((await db.doc('nicknames/n_old').get()).exists, isFalse);
      expect((await db.doc('nicknames/n_new').get()).exists, isTrue);
      expect(await repository.reserveNickname('other', 'Old'), isTrue);
    });

    test('allows changing only the capitals of your own name', () async {
      await repository.reserveNickname('me', 'champion');

      expect(await repository.reserveNickname('me', 'Champion'), isTrue);
      expect((await db.doc('players/me').get())['nickname'], 'Champion');
    });
  });

  group('nickname chosen offline', () {
    test('is queued when there is no connection', () async {
      final offline = OfflineFirestore();
      when(() => offline.collection(any())).thenThrow(
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
      );
      final repository = PlayerRepository(local: local, db: offline);

      expect(await repository.saveNickname('me', 'Champion'), isTrue);
      verify(
        () => local.setNickname('me', 'Champion', queued: true),
      ).called(1);
    });

    test('is uploaded and leaves the queue', () async {
      when(() => local.queuedNickname('me')).thenAnswer((_) async => 'Queued');

      expect(await repository.uploadQueuedNickname('me'), isTrue);
      expect((await db.doc('players/me').get())['nickname'], 'Queued');
      verify(() => local.setNickname('me', 'Queued')).called(1);
    });

    test('is dropped if another player took it meanwhile', () async {
      await repository.reserveNickname('other', 'Queued');
      when(() => local.queuedNickname('me')).thenAnswer((_) async => 'Queued');

      expect(await repository.uploadQueuedNickname('me'), isFalse);
      verify(() => local.setNickname('me', null)).called(1);
    });
  });

  test('watchProfile follows nickname changes and saves them', () async {
    await db.doc('players/me').set({'nickname': 'Cloud'});

    final player = await repository.watchProfile(member).first;

    expect(player.displayName, 'Cloud');
    verify(() => local.save(any())).called(1);
  });
}
