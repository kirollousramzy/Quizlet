import 'game_settings.dart';
import 'trivia_question.dart';

/// Whether a challenge is in Firestore or still queued on this phone.
enum ChallengeStatus {
  sent(''),
  waiting(' · Waiting to send'),
  rejected(' · Friend code not found');

  const ChallengeStatus(this.label);

  final String label;
}

class FriendChallenge {
  const FriendChallenge({
    required this.id,
    required this.senderUid,
    required this.recipientUid,
    required this.category,
    required this.difficulty,
    required this.questions,
    required this.createdAt,
    this.status = ChallengeStatus.sent,
  });

  final String id;
  final String senderUid;
  final String recipientUid;
  final String category;
  final String difficulty;

  /// The exact question set, in the shared JSON format.
  final List<Object?> questions;
  final DateTime? createdAt;
  final ChallengeStatus status;

  int get questionCount => questions.length;

  List<TriviaQuestion> readQuestions() =>
      questions.map(TriviaQuestion.fromSharedJson).toList();

  GameSettings get settings => GameSettings(
    category: category,
    difficulty: difficulty,
    questionCount: questionCount,
    playerNames: const [],
  );
}
