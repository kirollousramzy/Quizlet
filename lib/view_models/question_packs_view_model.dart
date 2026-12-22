import 'package:flutter/foundation.dart';

import '../models/question_pack.dart';
import '../repositories/question_pack_repository.dart';

export '../repositories/question_pack_repository.dart' show PackSummary;

/// View-model of the question packs list: loading, sharing and importing
/// packs. Navigation and dialogs stay in the screen.
class QuestionPacksViewModel extends ChangeNotifier {
  /// [repository] can be replaced in tests.
  QuestionPacksViewModel({
    required this.ownerUid,
    required this.canShare,
    QuestionPackRepository? repository,
  }) : _repository = repository ?? QuestionPackRepository();

  final String ownerUid;

  /// Guests can play their own packs but cannot share or import them.
  final bool canShare;
  final QuestionPackRepository _repository;

  late Future<List<PackSummary>> packs = _repository.list(ownerUid);

  /// True while an action runs, so a second one cannot start.
  bool busy = false;

  bool _disposed = false;

  static String? validateCode(String? value) =>
      QuestionPackRepository.isShareCode(value?.trim() ?? '')
      ? null
      : 'Enter the 20-character pack code.';

  void refresh() {
    packs = _repository.list(ownerUid);
    _notify();
  }

  Future<QuestionPack> loadPack(int id) async {
    final pack = await _repository.load(ownerUid, id);
    if (pack == null) {
      throw const FormatException('This pack could not be found.');
    }
    return pack;
  }

  /// Runs [action] while [busy] is true. Returns the message to show if it
  /// failed, or null if it worked or another action was already running.
  Future<String?> run(
    Future<void> Function() action, {
    required String failureMessage,
  }) async {
    if (busy) return null;
    _setBusy(true);
    try {
      await action();
      return null;
    } on FormatException catch (error) {
      return error.message;
    } on ArgumentError catch (error) {
      return error.message.toString();
    } catch (_) {
      return failureMessage;
    } finally {
      _setBusy(false);
    }
  }

  /// Shares pack [id] and returns its code. Offline the upload is queued.
  Future<({String code, bool online})> publish(int id) async {
    if (!canShare) {
      throw const FormatException('Sign in with an account to share packs.');
    }
    final pack = await loadPack(id);
    return _repository.share(pack, ownerUid: ownerUid);
  }

  /// Saves a copy of the shared pack with [code] and reloads the list.
  Future<void> importPack(String code) async {
    if (!canShare) {
      throw const FormatException(
        'Sign in with an account to import shared packs.',
      );
    }
    final pack = await _repository.fetch(code);
    await _repository.save(
      ownerUid: ownerUid,
      title: pack.title,
      questions: pack.questions,
    );
    refresh();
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
