import 'trivia_question.dart';

class QuestionPack {
  const QuestionPack({
    required this.id,
    required this.title,
    required this.questions,
  });

  final int id;
  final String title;
  final List<TriviaQuestion> questions;
}
