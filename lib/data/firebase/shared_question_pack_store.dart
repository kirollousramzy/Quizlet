import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../local/question_pack_store.dart';
import '../../models/trivia_question.dart';

class SharedQuestionPackStore {
  const SharedQuestionPackStore(this._firestore);

  final FirebaseFirestore _firestore;

  static bool isShareCode(String value) =>
      RegExp(r'^[a-zA-Z0-9]{20}$').hasMatch(value);

  String newCode() => _firestore.collection('shared_question_packs').doc().id;

  /// Publishing again with the same [code] does nothing.
  Future<String> publish(
    QuestionPack pack, {
    required String ownerUid,
    String? code,
  }) async {
    final questions = pack.questions
        .map((question) => question.toSharedJson())
        .toList();
    if (utf8
            .encode(jsonEncode({'title': pack.title, 'questions': questions}))
            .length >
        512 * 1024) {
      throw const FormatException('This pack is too large to share.');
    }
    final doc = _firestore.collection('shared_question_packs').doc(code);
    // Use a transaction so the code is only shown after the server saves it.
    await _firestore.runTransaction<void>(
      (transaction) async {
        if ((await transaction.get(doc)).exists) return;
        transaction.set(doc, {
          'ownerUid': ownerUid,
          'title': pack.title,
          'questions': questions,
          'createdAt': FieldValue.serverTimestamp(),
        });
      },
      timeout: const Duration(seconds: 15),
      maxAttempts: 2,
    );
    return doc.id;
  }

  Future<({String title, List<TriviaQuestion> questions})> fetch(
    String code,
  ) async {
    if (!isShareCode(code)) {
      throw const FormatException('Enter the 20-character pack code.');
    }
    final doc = await _firestore
        .collection('shared_question_packs')
        .doc(code)
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 15));
    final data = doc.data();
    if (data == null) {
      throw const FormatException('No question pack was found for this code.');
    }
    final title = data['title'];
    final questions = data['questions'];
    if (title is! String || questions is! List) {
      throw const FormatException('This shared pack cannot be read.');
    }
    return (title: title, questions: questions.map(_readQuestion).toList());
  }

  TriviaQuestion _readQuestion(Object? item) {
    try {
      return TriviaQuestion.fromSharedJson(item);
    } on FormatException {
      throw const FormatException('This shared pack has an invalid question.');
    }
  }
}
