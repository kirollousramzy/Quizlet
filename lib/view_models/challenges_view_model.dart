import 'package:flutter/foundation.dart';

import '../models/friend_challenge.dart';
import '../models/game_settings.dart';
import '../repositories/challenge_repository.dart';
import '../repositories/trivia_repository.dart';

/// View-model of the friend challenges list: the received and sent
/// challenges, the friend code and sending a new challenge.
class ChallengesViewModel extends ChangeNotifier {
  /// [repository] and [trivia] can be replaced in tests.
  ChallengesViewModel(
    this.uid, {
    ChallengeRepository? repository,
    TriviaRepository? trivia,
  }) : _repository = repository ?? ChallengeRepository(),
       _injectedTrivia = trivia;

  final String uid;
  final ChallengeRepository _repository;
  final TriviaRepository? _injectedTrivia;
  late final TriviaRepository _trivia = _injectedTrivia ?? TriviaRepository();

  late Stream<List<FriendChallenge>> inbox = _repository.watchInbox(uid);

  /// True shows the challenges the player sent, false the ones received.
  bool showSent = false;

  /// True while the friend code is saved or a challenge is sent.
  bool busy = false;

  bool _disposed = false;

  /// The challenges of the selected tab.
  List<FriendChallenge> visible(List<FriendChallenge> all) => all
      .where(
        (challenge) => showSent
            ? challenge.senderUid == uid
            : challenge.recipientUid == uid,
      )
      .toList();

  void selectSent(bool sent) {
    if (showSent == sent) return;
    showSent = sent;
    _notify();
  }

  /// Listens to the challenges again after a failed load.
  void retry() {
    inbox = _repository.watchInbox(uid);
    _notify();
  }

  /// Returns an error message, or null if [code] is a friend's code.
  String? validateFriendCode(String code) {
    if (code == uid) return 'Enter your friend’s code.';
    if (!ChallengeRepository.isFriendCode(code)) return 'Enter a valid friend code.';
    return null;
  }

  /// Lets friends send challenges to this player. Returns false on failure.
  Future<bool> enableFriendCode() async {
    _setBusy(true);
    try {
      await _repository.enableFriendCode(uid);
      return true;
    } catch (_) {
      return false;
    } finally {
      _setBusy(false);
    }
  }

  /// Loads a round with [settings] and sends it to [friendUid].
  /// Returns the message to show the player.
  Future<String> send(String friendUid, GameSettings settings) async {
    _setBusy(true);
    try {
      final round = await _trivia.loadRound(settings);
      final sent = await _repository.send(
        senderUid: uid,
        recipientUid: friendUid,
        settings: settings,
        questions: round.questions,
      );
      showSent = true;
      if (sent) return 'Challenge sent.';
      retry(); // Shows the queued challenge in the list.
      return 'Saved. It will be sent when you are online.';
    } on TriviaException catch (error) {
      return error.message;
    } on FormatException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not send the challenge. Try again online.';
    } finally {
      _setBusy(false);
    }
  }

  void _setBusy(bool value) {
    busy = value;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
