import 'dart:convert';

import 'quiz_database.dart';
import '../../models/trivia_question.dart';
import '../../models/question_pack.dart';

export '../../models/question_pack.dart';

class QuestionPackStore {
  Future<int> save({
    required String ownerUid,
    required String title,
    required List<TriviaQuestion> questions,
    int? packId,
  }) async {
    final name = title.trim();
    if (name.isEmpty) throw ArgumentError('Enter a pack title.');
    if (questions.length < 5 || questions.length > 50) {
      throw ArgumentError('A pack must have 5 to 50 questions.');
    }

    final questionRows = [
      for (var i = 0; i < questions.length; i++) _questionRow(i, questions[i]),
    ];
    final db = await QuizDatabase.open();
    return db.transaction((txn) async {
      final values = {
        'title': name,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      };
      final int id;
      if (packId == null) {
        id = await txn.insert('question_packs', {
          'owner_uid': ownerUid,
          ...values,
        });
      } else {
        id = packId;
        final updated = await txn.update(
          'question_packs',
          values,
          where: 'id = ? AND owner_uid = ?',
          whereArgs: [id, ownerUid],
        );
        if (updated == 0) throw StateError('Question pack was not found.');
        await txn.delete(
          'pack_questions',
          where: 'pack_id = ?',
          whereArgs: [id],
        );
      }

      final batch = txn.batch();
      for (final row in questionRows) {
        batch.insert('pack_questions', {'pack_id': id, ...row});
      }
      await batch.commit(noResult: true);
      return id;
    });
  }

  Future<List<({int id, String title, int questionCount})>> list(
    String ownerUid,
  ) async {
    final db = await QuizDatabase.open();
    final rows = await db.rawQuery(
      '''
      SELECT p.id, p.title, COUNT(*) AS question_count
      FROM question_packs AS p
      JOIN pack_questions AS q ON q.pack_id = p.id
      WHERE p.owner_uid = ?
      GROUP BY p.id
      ORDER BY p.updated_at DESC, p.id DESC
    ''',
      [ownerUid],
    );
    return [
      for (final row in rows)
        (
          id: row['id'] as int,
          title: row['title'] as String,
          questionCount: row['question_count'] as int,
        ),
    ];
  }

  Future<QuestionPack?> load(String ownerUid, int packId) async {
    final db = await QuizDatabase.open();
    final rows = await db.rawQuery(
      '''
      SELECT p.title, q.question, q.answers, q.correct_index
      FROM question_packs AS p
      JOIN pack_questions AS q ON q.pack_id = p.id
      WHERE p.id = ? AND p.owner_uid = ?
      ORDER BY q.position
    ''',
      [packId, ownerUid],
    );
    if (rows.isEmpty) return null;
    return QuestionPack(
      id: packId,
      title: rows.first['title'] as String,
      questions: List.unmodifiable(rows.map(_readQuestion)),
    );
  }

  /// A pack shared offline waits here until it can be uploaded.
  Future<void> queueShare(String code, int packId) async {
    final db = await QuizDatabase.open();
    await db.insert('pending_shares', {'code': code, 'pack_id': packId});
  }

  Future<List<({String code, int packId})>> queuedShares(String uid) async {
    final db = await QuizDatabase.open();
    final rows = await db.rawQuery(
      'SELECT s.code, s.pack_id FROM pending_shares AS s '
      'JOIN question_packs AS p ON p.id = s.pack_id WHERE p.owner_uid = ?',
      [uid],
    );
    return [
      for (final row in rows)
        (code: row['code'] as String, packId: row['pack_id'] as int),
    ];
  }

  Future<void> removeShare(String code) async {
    final db = await QuizDatabase.open();
    await db.delete('pending_shares', where: 'code = ?', whereArgs: [code]);
  }

  Map<String, Object> _questionRow(int position, TriviaQuestion question) {
    final text = question.text.trim();
    final answers = question.answers.map((answer) => answer.trim()).toList();
    final correctIndex = answers.indexOf(question.correctAnswer.trim());
    if (text.isEmpty ||
        answers.length != 4 ||
        answers.any((answer) => answer.isEmpty) ||
        answers.map((answer) => answer.toLowerCase()).toSet().length != 4 ||
        correctIndex < 0) {
      throw ArgumentError(
        'Question ${position + 1} needs text, four different answers '
        'and a correct answer.',
      );
    }
    return {
      'position': position,
      'question': text,
      'answers': jsonEncode(answers),
      'correct_index': correctIndex,
    };
  }

  TriviaQuestion _readQuestion(Map<String, Object?> row) {
    final answers = (jsonDecode(row['answers'] as String) as List)
        .cast<String>();
    return TriviaQuestion(
      text: row['question'] as String,
      answers: List.unmodifiable(answers),
      correctAnswer: answers[row['correct_index'] as int],
    );
  }
}
