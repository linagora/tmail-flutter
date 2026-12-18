import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/email_drive_results.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/email_results_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/lookup_answer_batch.dart';

part 'save_to_drive_results_notifier.g.dart';

/// Known Drive results by email key (`<accountId>:<emailId>`) then blob ID.
/// Cleared when the account changes or on logout.
@Riverpod(keepAlive: true)
class SaveToDriveResultsNotifier extends _$SaveToDriveResultsNotifier {
  static const lookupFreshFor = Duration(seconds: 60);
  static const evictAfter = Duration(minutes: 5);

  int _generation = 0;
  final _shown = <String>{};
  final _evictions = <String, Timer>{};

  /// Emails whose 5 minutes ran out while a view showed them: `hide` evicts them.
  final _dueWhileShown = <String>{};

  /// Changes on every clear: a result that started before it is dropped.
  int get generation => _generation;

  @override
  Map<String, EmailDriveResults> build() {
    ref.listen<ActiveAccount?>(activeAccountProvider, (previous, next) {
      if (previous?.accountId != next?.accountId) _clear();
    });
    ref.onDispose(_cancelEvictions);
    return const {};
  }

  BlobDriveResult? resultOf(String emailKey, String blobId) =>
      state[emailKey]?.blobs[blobId];

  bool isLookupFresh(String emailKey, DateTime now) {
    final at = state[emailKey]?.lookupAt;
    return at != null && now.difference(at) < lookupFreshFor;
  }

  void show(String emailKey) {
    _shown.add(emailKey);
  }

  void hide(String emailKey) {
    _shown.remove(emailKey);
    if (!_dueWhileShown.remove(emailKey) || !ref.mounted) return;
    // Runs in a dispose callback: the state cannot change here.
    _evictions[emailKey] = Timer(Duration.zero, () => _evict(emailKey));
  }

  void writeSaveOutcome(
    EmailResultsScope scope,
    String blobId,
    BlobDriveResult result,
  ) {
    if (!_accepts(scope)) return;
    final current = state[scope.emailKey];
    _put(
      scope.emailKey,
      EmailDriveResults(
        blobs: {...?current?.blobs, blobId: result},
        lookupAt: current?.lookupAt,
      ),
    );
  }

  void writeLookup(EmailResultsScope scope, LookupAnswerBatch batch) {
    if (!_accepts(scope)) return;
    final blobs = batch.applyTo(state[scope.emailKey]?.blobs ?? const {});
    final lookupAt = batch.complete ? batch.answeredAt : state[scope.emailKey]?.lookupAt;
    _put(scope.emailKey, EmailDriveResults(blobs: blobs, lookupAt: lookupAt));
  }

  /// A recovery LOOKUP with no answer returns the file to idle and makes the email stale.
  void dropNotConfirmed(EmailResultsScope scope, String blobId, {required DateTime askedAt}) {
    if (!_accepts(scope)) return;
    final current = state[scope.emailKey];
    if (current == null || current.blobs[blobId] is! BlobNotConfirmedResult) return;
    final lookupAt = current.lookupAt;
    // Only the recovery LOOKUP answers for the unknown outcome, an earlier answer must be asked again.
    final answeredSince = lookupAt != null && lookupAt.isAfter(askedAt);
    _put(scope.emailKey, EmailDriveResults(
      blobs: {...current.blobs}..remove(blobId),
      lookupAt: answeredSince ? lookupAt : null,
    ));
  }

  /// False once another account is shown or the store was cleared since [scope] was made.
  bool isCurrent(EmailResultsScope scope) => _accepts(scope);

  bool _accepts(EmailResultsScope scope) =>
      scope.generation == _generation &&
      ref.read(activeAccountProvider)?.accountId == scope.accountId;

  void _put(String emailKey, EmailDriveResults entry) {
    state = {...state, emailKey: entry};
    _armEviction(emailKey);
  }

  void _armEviction(String emailKey) {
    _dueWhileShown.remove(emailKey);
    _evictions.remove(emailKey)?.cancel();
    _evictions[emailKey] = Timer(evictAfter, () => _evict(emailKey));
  }

  void _evict(String emailKey) {
    _evictions.remove(emailKey);
    final entry = state[emailKey];
    if (entry == null) return;
    if (_shown.contains(emailKey)) {
      _dueWhileShown.add(emailKey);
      return;
    }
    if (entry.hasNotConfirmed) return;
    state = {...state}..remove(emailKey);
  }

  void _clear() {
    _generation++;
    _cancelEvictions();
    _dueWhileShown.clear();
    state = const {};
  }

  void _cancelEvictions() {
    for (final timer in _evictions.values) {
      timer.cancel();
    }
    _evictions.clear();
  }
}
