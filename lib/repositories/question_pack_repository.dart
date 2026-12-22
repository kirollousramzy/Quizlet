import 'package:cloud_firestore/cloud_firestore.dart';

import '../data/firebase/offline.dart';
import '../data/firebase/shared_question_pack_store.dart';
import '../data/local/question_pack_store.dart';
import '../models/trivia_question.dart';

typedef PackSummary = ({int id, String title, int questionCount});

/// Custom packs in SQLite, and the shared copies in Firestore.
class QuestionPackRepository {
  /// [store] and [shared] can be replaced in tests.
  QuestionPackRepository({
    QuestionPackStore? store,
    SharedQuestionPackStore? shared,
  }) : _store = store ?? QuestionPackStore(),
       _injectedShared = shared;

  final QuestionPackStore _store;
  final SharedQuestionPackStore? _injectedShared;
  late final _shared =
      _injectedShared ?? SharedQuestionPackStore(FirebaseFirestore.instance);

  static bool isShareCode(String value) =>
      SharedQuestionPackStore.isShareCode(value);

  Future<List<PackSummary>> list(String ownerUid) => _store.list(ownerUid);

  Future<QuestionPack?> load(String ownerUid, int id) =>
      _store.load(ownerUid, id);

  Future<int> save({
    required String ownerUid,
    required String title,
    required List<TriviaQuestion> questions,
    int? packId,
  }) => _store.save(
    ownerUid: ownerUid,
    title: title,
    questions: questions,
    packId: packId,
  );

  Future<({String title, List<TriviaQuestion> questions})> fetch(String code) =>
      _shared.fetch(code);

  /// Shares [pack]. Without a connection it is queued ([online] is false)
  /// and the code works after the upload.
  Future<({String code, bool online})> share(
    QuestionPack pack, {
    required String ownerUid,
  }) async {
    final code = _shared.newCode();
    try {
      await _shared.publish(pack, ownerUid: ownerUid, code: code);
      return (code: code, online: true);
    } catch (error) {
      if (!isOffline(error)) rethrow;
      await _store.queueShare(code, pack.id);
      return (code: code, online: false);
    }
  }

  /// Uploads the packs [uid] shared offline.
  Future<void> uploadQueued(String uid) async {
    for (final share in await _store.queuedShares(uid)) {
      final pack = await _store.load(uid, share.packId);
      if (pack != null) {
        await _shared.publish(pack, ownerUid: uid, code: share.code);
      }
      await _store.removeShare(share.code);
    }
  }
}
