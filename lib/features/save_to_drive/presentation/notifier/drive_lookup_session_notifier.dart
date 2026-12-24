import 'dart:async';

import 'package:core/utils/app_logger.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_activity.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_lookup_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_unreachable_error.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/email_drive_results.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/email_results_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/lookup_answer_batch.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_to_drive_keyword.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_lookup_asked_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/foreground_gate_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_support_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/saved_to_drive_keyword_provider.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:workplace/domain/entity/bridge_policy.dart';
import 'package:workplace/domain/entity/drive_attachment_reference.dart';
import 'package:workplace/domain/entity/drive_lookup_answer.dart';
import 'package:workplace/presentation/intent_client/drive_intent_cancel_signal.dart';
import 'package:workplace/presentation/intent_client/drive_intent_client.dart';
import 'package:workplace/domain/usecase/workplace_closure_call.dart';

part 'drive_lookup_session_notifier.g.dart';

/// LOOKUPs started from one conversation view, one per email at a time.
/// Leaving the view disposes it: the running LOOKUP is cut and its answer dropped.
/// State = keys that show Checking: an email key (LOOKUP on open, every file)
/// or a blob key `emailKey/blobId` (pre-save or recovery, that file only).
@riverpod
class DriveLookupSession extends _$DriveLookupSession {
  late DriveIntentCancelSignal _stop;
  final _targets = <String, DriveLookupTarget>{};
  final _running = <String, Future<void>>{};
  final _keywordRequested = <String>{};
  final _timers = <String, Timer>{};
  final _recoveries = <String, Completer<void>>{};

  /// The stack's 10 s download deadline plus a margin (ADR-0121).
  static const recoveryDelay = Duration(seconds: 15);

  @override
  Set<String> build(DriveSaveScopeKey key) {
    _stop = DriveIntentCancelSignal();
    ref.onDispose(_disposeWork);
    _targets.clear();
    _running.clear();
    _timers.clear();
    _recoveries.clear();
    return const {};
  }

  void _disposeWork() {
    _stop.cancel();
    for (final timer in _timers.values) {
      timer.cancel();
    }
    for (final done in _recoveries.values) {
      if (!done.isCompleted) done.complete();
    }
  }

  void register(DriveLookupTarget target) => _targets[target.emailKey] = target;

  /// Runs a LOOKUP for an email that has the `savedtodrive` keyword, and
  /// recovers files whose save was left unknown (a save cut by leaving the view).
  void onOpen(DriveLookupTarget target) {
    register(target);
    // Ends the due-on-open Checking even when no LOOKUP starts (fresh, no keyword).
    ref.read(driveLookupAskedProvider(key).notifier).mark(target.emailKey);
    final results = ref.read(saveToDriveResultsProvider.notifier);
    for (final blobId in target.blobIds) {
      final result = results.resultOf(target.emailKey, blobId.value);
      if (result is BlobNotConfirmedResult) {
        scheduleRecovery(target.accountId, target.emailKey, blobId.value, result.dispatchedAt);
      }
    }
    final due = isLookupDueOnOpen(
      hasKeyword: target.hasKeyword,
      stored: ref.read(saveToDriveResultsProvider)[target.emailKey],
      canLookup: ref.read(saveToDriveAvailabilityProvider).canLookup,
      now: DateTime.now(),
    );
    if (due && target.blobIds.isNotEmpty) unawaited(ensure(target.emailKey));
  }

  /// Completes when the recovery of [blobKey] ends; null when none is pending.
  Future<void>? recoveryOf(String blobKey) => _recoveries[blobKey]?.future;

  /// A fresh LOOKUP for one file, no earlier than [recoveryDelay] after [dispatchedAt].
  /// No answer returns the file to idle.
  void scheduleRecovery(
    AccountId accountId,
    String emailKey,
    String blobId,
    DateTime? dispatchedAt,
  ) {
    final blobKey = '$emailKey/$blobId';
    if (!ref.mounted || _timers.containsKey(blobKey) || _recoveries.containsKey(blobKey)) return;
    final results = ref.read(saveToDriveResultsProvider.notifier);
    final scope = EmailResultsScope(
      accountId: accountId,
      emailKey: emailKey,
      generation: results.generation,
    );
    final wait = (dispatchedAt ?? DateTime.now()).add(recoveryDelay).difference(DateTime.now());
    final done = _recoveries[blobKey] = Completer<void>();
    final stop = _stop;
    _timers[blobKey] = Timer(
      wait.isNegative ? Duration.zero : wait,
      () => _recover(scope, blobId, results, done, stop),
    );
  }

  Future<void> _recover(
    EmailResultsScope scope,
    String blobId,
    SaveToDriveResultsNotifier results,
    Completer<void> done,
    DriveIntentCancelSignal stop,
  ) async {
    final blobKey = '${scope.emailKey}/$blobId';
    _timers.remove(blobKey);
    try {
      // A LOOKUP that started before the unknown outcome cannot answer for it.
      await _running[scope.emailKey];
      // Leaving the view disposed `ref`.
      if (stop.isCancelled) return;
      // A LOOKUP cut in the background would drop the unknown outcome without an answer.
      await ref.read(foregroundGateProvider)(stop.whenCancelled);
      if (stop.isCancelled) return;
      final askedAt = DateTime.now();
      await ensure(scope.emailKey, force: true, forBlob: blobKey);
      if (ref.mounted && identical(stop, _stop)) results.dropNotConfirmed(scope, blobId, askedAt: askedAt);
    } catch (error, stack) {
      logError('DriveLookupSession::recover: failed', exception: error, stackTrace: stack);
    } finally {
      if (identical(_recoveries[blobKey], done)) _recoveries.remove(blobKey);
      if (!done.isCompleted) done.complete();
    }
  }

  /// Completes with the LOOKUP of [emailKey]: the running one, a new one, or at once
  /// when the stored answer is fresh. Never throws. Checking shows on [forBlob] only
  /// when given, else on every file of the email.
  Future<void> ensure(String emailKey, {bool force = false, String? forBlob}) {
    final target = _targets[emailKey];
    final platformUrl = _lookupPlatformUrl();
    if (target == null || platformUrl == null) return Future.value();
    final results = ref.read(saveToDriveResultsProvider.notifier);
    if (!force && results.isLookupFresh(emailKey, DateTime.now())) return Future.value();
    final running = _running[emailKey] ??= _run(target, platformUrl, results);
    return _showChecking(forBlob ?? emailKey, running);
  }

  /// Adds [checkKey] at once (an async body runs to its first await) and removes it when [running] ends.
  Future<void> _showChecking(String checkKey, Future<void> running) async {
    state = {...state, checkKey};
    try {
      await running;
    } finally {
      if (ref.mounted) state = {...state}..remove(checkKey);
    }
  }

  /// Null when the view is gone or the gates do not allow LOOKUP.
  Uri? _lookupPlatformUrl() {
    if (!ref.mounted) return null;
    final availability = ref.read(saveToDriveAvailabilityProvider);
    return availability.canLookup ? availability.platformUrl : null;
  }

  Future<void> _run(
    DriveLookupTarget target,
    Uri platformUrl,
    SaveToDriveResultsNotifier results,
  ) async {
    final emailKey = target.emailKey;
    try {
      await _lookup(target, platformUrl, results);
    } catch (error, stack) {
      if (isDriveUnreachableError(error)) {
        logWarning('DriveLookupSession::run: Drive could not be reached: ${error.runtimeType}');
      } else {
        logError('DriveLookupSession::run: failed', exception: error, stackTrace: stack);
      }
    } finally {
      _running.remove(emailKey);
    }
  }

  Future<void> _lookup(
    DriveLookupTarget target,
    Uri platformUrl,
    SaveToDriveResultsNotifier results,
  ) async {
    final generation = results.generation;
    final startedAt = DateTime.now();
    final blobIdByRefId = <String, String>{};
    final references = <DriveAttachmentReference>[];
    for (final blobId in target.blobIds) {
      final reference = DriveAttachmentReference(
        accountId: target.accountId.id.value,
        emailId: target.emailId.id.value,
        blobId: blobId.value,
      );
      blobIdByRefId[reference.id] = blobId.value;
      references.add(reference);
    }
    final client = ref.read(driveIntentClientProvider);
    final answer = await ref.read(workplaceAccessModeRunnerProvider).run(
          platformUrl,
          WorkplaceClosureCall(
            BridgePolicy.noBearerReplay,
            (mode) => client.lookup(mode, platformUrl, references, cancel: _stop),
          ),
        );
    if (!ref.mounted) return;
    logInfo(
      'DriveLookupSession::lookup: ${answer.runtimeType}, '
      '${(references.length / DriveIntentClient.lookupChunkSize).ceil()} chunk(s), '
      '${DateTime.now().difference(startedAt).inMilliseconds} ms',
    );
    switch (answer) {
      case DriveLookupUnsupported():
        ref.read(saveToDriveSupportProvider.notifier).markUnsupported(WorkplaceAction.lookup);
      case DriveLookupAnswered(:final fileIdByRefId, :final unanswered):
        _store(target, results, generation, startedAt, unanswered.isEmpty, {
          for (final entry in fileIdByRefId.entries)
            if (blobIdByRefId[entry.key] case final blobId?) blobId: entry.value,
        });
    }
  }

  void _store(
    DriveLookupTarget target,
    SaveToDriveResultsNotifier results,
    int generation,
    DateTime startedAt,
    bool complete,
    Map<String, String?> fileIdByBlobId,
  ) {
    // No answer keeps the stored state and leaves the LOOKUP stale.
    if (fileIdByBlobId.isEmpty) return;
    final prefix = '${target.emailKey}/';
    results.writeLookup(
      EmailResultsScope(
        accountId: target.accountId,
        emailKey: target.emailKey,
        generation: generation,
      ),
      LookupAnswerBatch(
        fileIdByBlobId: fileIdByBlobId,
        startedAt: startedAt,
        answeredAt: DateTime.now(),
        complete: complete,
        savingBlobIds: {
          for (final activity in ref.read(driveSaveSessionProvider(key)).entries)
            if (activity.value == BlobActivity.saving && activity.key.startsWith(prefix))
              activity.key.substring(prefix.length),
        },
      ),
    );
    if (fileIdByBlobId.values.any((fileId) => fileId != null)) _markEmailSaved(target);
  }

  /// Best effort: a failed write is logged and the answer stays.
  void _markEmailSaved(DriveLookupTarget target) {
    if (target.hasKeyword || !_keywordRequested.add(target.emailKey)) return;
    unawaited(
      ref
          .read(savedToDriveKeywordRepositoryProvider)
          .addLabelToEmail(target.session, target.accountId, target.emailId, savedToDriveKeyword)
          .catchError((Object error, StackTrace stack) {
        if (isSavedToDriveKeywordRefused(error)) {
          logWarning('DriveLookupSession::markSavedToDrive: refused: $error');
          return;
        }
        _keywordRequested.remove(target.emailKey);
        logError('DriveLookupSession::markSavedToDrive: failed', exception: error, stackTrace: stack);
      }),
    );
  }
}
