import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quizlet/repositories/player_repository.dart';
import 'package:quizlet/data/local/player_store.dart';
import 'package:quizlet/view_models/profile_view_model.dart';

import '../../helpers/settle.dart';

class MockPlayerRepository extends Mock implements PlayerRepository {}

const guest = LocalPlayer(uid: 'guest1', isGuest: true);
const member = LocalPlayer(uid: 'me', isGuest: false, email: 'me@example.com');

void main() {
  late MockPlayerRepository repository;
  late ProfileViewModel model;

  setUpAll(() => registerFallbackValue(guest));

  setUp(() {
    repository = MockPlayerRepository();
    model = ProfileViewModel(repository: repository);
    when(() => repository.open(any())).thenAnswer(
      (call) async => call.positionalArguments.single as LocalPlayer,
    );
  });

  tearDown(() => model.dispose());

  group('setPlayer', () {
    test('opens a guest without listening to the cloud profile', () async {
      await model.setPlayer(guest);

      expect(model.player?.uid, 'guest1');
      verify(() => repository.open(guest)).called(1);
      verifyNever(() => repository.watchProfile(any()));
    });

    test('loads the saved nickname of a registered player', () async {
      when(
        () => repository.open(member),
      ).thenAnswer((_) async => member.withNickname('Saved'));
      when(
        () => repository.watchProfile(any()),
      ).thenAnswer((_) => const Stream.empty());

      await model.setPlayer(member);

      expect(model.player?.displayName, 'Saved');
    });

    test('follows nickname changes from the cloud', () async {
      final updates = StreamController<LocalPlayer>();
      when(
        () => repository.watchProfile(any()),
      ).thenAnswer((_) => updates.stream);
      var notified = 0;
      model.addListener(() => notified++);

      await model.setPlayer(member);
      updates.add(member.withNickname('Cloud'));
      await settle();

      expect(model.player?.displayName, 'Cloud');
      expect(notified, 2);
      await updates.close();
    });

    test('keeps the account if the saved profile cannot load', () async {
      when(() => repository.open(any())).thenThrow(StateError('locked'));

      await model.setPlayer(guest);

      expect(model.player?.uid, 'guest1');
    });

    test('clears the player on sign-out', () async {
      await model.setPlayer(guest);
      await model.setPlayer(null);

      expect(model.player, isNull);
    });
  });

  group('saveNickname', () {
    setUp(() {
      when(
        () => repository.watchProfile(any()),
      ).thenAnswer((_) => const Stream.empty());
    });

    test('asks a guest to sign in', () async {
      await model.setPlayer(guest);

      expect(await model.saveNickname('Player'), contains('Sign in'));
      verifyNever(() => repository.saveNickname(any(), any()));
    });

    test('rejects an invalid nickname before contacting the cloud', () async {
      await model.setPlayer(member);

      expect(await model.saveNickname('ab'), isNotNull);
      verifyNever(() => repository.saveNickname(any(), any()));
    });

    test('reports a nickname that is already taken', () async {
      when(
        () => repository.saveNickname('me', 'Taken'),
      ).thenAnswer((_) async => false);
      await model.setPlayer(member);

      expect(await model.saveNickname('Taken'), contains('taken'));
      expect(model.player?.displayName, isNull);
    });

    test('saves a free nickname', () async {
      when(
        () => repository.saveNickname('me', 'Champion'),
      ).thenAnswer((_) async => true);
      await model.setPlayer(member);

      expect(await model.saveNickname('  Champion  '), isNull);
      expect(model.player?.displayName, 'Champion');
    });

    test('reports a failed save', () async {
      when(
        () => repository.saveNickname(any(), any()),
      ).thenThrow(Exception('offline'));
      await model.setPlayer(member);

      expect(await model.saveNickname('Champion'), contains('Could not save'));
    });
  });

  test('a queued nickname that was taken reloads the online one', () async {
    when(
      () => repository.watchProfile(any()),
    ).thenAnswer((_) => const Stream.empty());
    when(
      () => repository.uploadQueuedNickname('me'),
    ).thenAnswer((_) async => false);
    await model.setPlayer(member);

    await model.uploadQueuedNickname();

    verify(() => repository.open(any())).called(2);
  });
}
