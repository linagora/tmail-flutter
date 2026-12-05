import 'dart:async';

import 'package:core/utils/app_logger.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/base/handle_urgent_exception.dart';
import 'package:tmail_ui_user/features/email/domain/repository/email_repository.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_activity.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_unreachable_error.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_one_end.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/email_results_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_failure_cause.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_in_run.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_to_drive_keyword.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/actions/drive_organizer.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/feedback/save_to_drive_feedback.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_lookup_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_progress_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_upload.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/email_save_queue.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/saved_to_drive_keyword_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_support_notifier.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:workplace/domain/entity/bridge_policy.dart';
import 'package:workplace/data/transport/workplace_access_session.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';

part 'drive_save_session_notifier.g.dart';

/// Save queues of one conversation view, one per email, run one after another
/// in start order with one UPLOAD at a time. State: blob key -> what it is doing.
/// Leaving the view disposes it: the running upload is cut and nothing shows.
@riverpod
class DriveSaveSession extends _$DriveSaveSession {
  final _queues = <String, EmailSaveQueue>{};
  final _keywordRequested = <String>{};
  late final _uploader = DriveAttachmentUploader(ref);
  final _savedThisRun = <SavedInRun>[];
  bool _pumping = false;

  @override
  Map<String, BlobActivity> build(DriveSaveScopeKey key) {
    // Keeps the progress alive with the session, without rebuilding it.
    ref.listen(driveSaveProgressProvider(key), (_, __) {});
    ref.onDispose(() {
      for (final queue in _queues.values) {
        queue.cancel.cancel();
      }
    });
    return const {};
  }

  void saveOne(SaveToDriveTarget target) => save([target]);

  /// Adds the files to their email's queue, a running queue takes only the new ones.
  void save(List<SaveToDriveTarget> targets) {
    if (!ref.mounted) return;
    final results = ref.read(saveToDriveResultsProvider.notifier);
    final generation = results.generation;
    try {
      ref.read(savedToDriveKeywordRepositoryProvider);
    } catch (error, stack) {
      // Checked before queueing: a chip left queued would never leave that state.
      logError('DriveSaveSession::save: no email repository', exception: error, stackTrace: stack);
      return;
    }
    var added = false;
    for (final target in targets) {
      if (!_isQueueable(target, results)) continue;
      _queues
          .putIfAbsent(target.emailKey, () => EmailSaveQueue(target.emailKey))
          .add((target: target, generation: generation));
      state = {...state, target.blobKey: BlobActivity.queued};
      added = true;
    }
    if (!added) return;
    _publishProgress();
    if (!_pumping) unawaited(_pump());
  }

  bool _isQueueable(SaveToDriveTarget target, SaveToDriveResultsNotifier results) {
    final blobId = target.attachment.blobId;
    if (blobId == null || state.containsKey(target.blobKey)) return false;
    // A queue being stopped takes no new file: it would stay queued for good.
    if (_queues[target.emailKey]?.cancel.isCancelled == true) return false;
    return results.resultOf(target.emailKey, blobId.value)?.showsSaved != true;
  }

  /// A running queue is cut where it is and reports its counts. A waiting one just leaves.
  void stop(String emailKey) {
    if (!ref.mounted) return;
    final queue = _queues[emailKey];
    if (queue == null) return;
    if (_pumping && identical(queue, _queues.values.first)) {
      queue.userStop = true;
      _returnPendingToIdle(queue);
      queue.cancel.cancel();
    } else {
      _discard(queue);
    }
    _publishProgress();
  }

  Future<void> _pump() async {
    _pumping = true;
    try {
      while (ref.mounted && _queues.isNotEmpty) {
        final queue = _queues.values.first;
        try {
          await _runInSession(queue);
        } finally {
          _finishQueue(queue);
        }
      }
    } catch (error, stack) {
      logError('DriveSaveSession::pump: failed', exception: error, stackTrace: stack);
    } finally {
      _pumping = false;
    }
  }

  /// Always removes the queue, so a failure cannot leave its files queued for good.
  void _finishQueue(EmailSaveQueue queue) {
    _queues.remove(queue.emailKey);
    if (!ref.mounted) return;
    _returnPendingToIdle(queue);
    _announceSafely(queue);
    _publishProgress();
  }

  /// One Workplace session for the whole run. A failed exchange ends the run as unreachable.
  Future<void> _runInSession(EmailSaveQueue queue) async {
    try {
      final platformUrl = ref.read(saveToDriveAvailabilityProvider).platformUrl;
      if (platformUrl == null) return await _runQueue(queue, null);
      await ref
          .read(workplaceAccessModeRunnerProvider)
          .runSession(platformUrl, BridgePolicy.noBearerReplay, (session) => _runQueue(queue, session));
    } catch (error, stack) {
      if (isDriveUnreachableError(error)) {
        logWarning('DriveSaveSession::session: Drive could not be reached: ${error.runtimeType}');
      } else {
        logError('DriveSaveSession::session: failed', exception: error, stackTrace: stack);
      }
      queue.firstCause ??= SaveToDriveFailureCause.unreachable;
    }
  }

  Future<void> _runQueue(EmailSaveQueue queue, WorkplaceAccessSession? session) async {
    while (_canRun(queue)) {
      final item = queue.pending.removeFirst();
      await _runOne(queue, item, session);
      if (!ref.mounted) return;
      state = {...state}..remove(item.target.blobKey);
      queue.done++;
      _publishProgress();
    }
  }

  bool _canRun(EmailSaveQueue queue) =>
      ref.mounted && queue.pending.isNotEmpty && !queue.cancel.isCancelled;

  /// Never throws, so one failed save cannot stop the saves queued behind it.
  Future<void> _runOne(
    EmailSaveQueue queue,
    QueuedSave item,
    WorkplaceAccessSession? session,
  ) async {
    final target = item.target;
    try {
      final results = ref.read(saveToDriveResultsProvider.notifier);
      final support = ref.read(saveToDriveSupportProvider.notifier);
      final repository = ref.read(savedToDriveKeywordRepositoryProvider);
      // Still queued while Drive is asked: a hit must be able to mark it saved.
      if (await _isSavedAlready(queue, target, results)) {
        if (queue.cancel.isCancelled && ref.mounted) queue.notSaved++;
        return;
      }
      if (!ref.mounted) return;
      state = {...state, target.blobKey: BlobActivity.saving};
      final end = await _uploader.upload(target, queue.cancel, session);
      _record(queue, item, end, results, support, repository);
    } catch (error, stack) {
      logError('DriveSaveSession::run: failed', exception: error, stackTrace: stack);
      if (ref.mounted) queue.notSaved++;
    }
  }

  /// Results outlive the view: a file that ended while leaving is kept.
  void _record(
    EmailSaveQueue queue,
    QueuedSave item,
    SaveOneEnd end,
    SaveToDriveResultsNotifier results,
    SaveToDriveSupportNotifier support,
    EmailRepository repository,
  ) {
    final target = item.target;
    final outcome = end.outcome;
    if (end.marksUnsupported) support.markUnsupported(WorkplaceAction.upload);
    if (end.marksDriveMissing) support.markUnsupported(WorkplaceAction.lookup);
    if (outcome != null) _writeOutcome(results, target, outcome, item.generation);
    // Left the view or an urgent error took over: no toast, so it is not counted.
    if (end is! SaveOneSilent) queue.count(outcome, end.cause);
    if (outcome is DriveUploadSaved || outcome is DriveUploadSavedUnreferenced) {
      _markEmailSaved(repository, target);
      final scope = EmailResultsScope(
        accountId: target.accountId,
        emailKey: target.emailKey,
        generation: item.generation,
      );
      final saved = SavedInRun.of(scope, target.attachment.blobId!.value, outcome!);
      if (saved != null) _savedThisRun.add(saved);
    }
    if (ref.mounted) _stopOnFatalCause(queue, end.cause);
  }

  /// Full Drive, forbidden or unsupported UPLOAD end this run and every waiting one.
  void _stopOnFatalCause(EmailSaveQueue queue, SaveToDriveFailureCause? cause) {
    const fatal = {
      SaveToDriveFailureCause.driveFull,
      SaveToDriveFailureCause.denied,
      SaveToDriveFailureCause.unavailable,
    };
    if (!fatal.contains(cause)) return;
    queue.stopCause = cause;
    _returnPendingToIdle(queue);
    for (final waiting in _queues.values.where((other) => !identical(other, queue)).toList()) {
      _discard(waiting);
    }
  }

  /// The files a stop returns to idle count as not saved.
  void _returnPendingToIdle(EmailSaveQueue queue) {
    for (final item in queue.pending) {
      state = {...state}..remove(item.target.blobKey);
      queue.notSaved++;
    }
    queue.pending.clear();
  }

  void _discard(EmailSaveQueue queue) {
    for (final item in queue.pending) {
      state = {...state}..remove(item.target.blobKey);
    }
    queue.pending.clear();
    queue.cancel.cancel();
    _queues.remove(queue.emailKey);
  }

  void _publishProgress() {
    if (!ref.mounted) return;
    ref.read(driveSaveProgressProvider(key).notifier).publish({
      for (final queue in _queues.values)
        queue.emailKey: SaveQueueProgress(done: queue.done, total: queue.total),
    });
  }

  void _announceSafely(EmailSaveQueue queue) {
    try {
      _announce(queue);
    } catch (error, stack) {
      logError('DriveSaveSession::announce: failed', exception: error, stackTrace: stack);
    }
  }

  /// One toast per queue run, none when the user left or nothing started.
  /// Organize moves what the whole run saved: only its last toast offers it.
  void _announce(EmailSaveQueue queue) {
    final lastOfRun = _queues.isEmpty;
    try {
      final context = ref.mounted ? currentOverlayContext : null;
      if (context == null || !context.mounted) return;
      final onOrganize = lastOfRun ? _organizeCallback(context, List.of(_savedThisRun)) : null;
      final summary = queue.summary;
      if (summary.isEmpty) {
        // The last file ended with no toast of its own (LOOKUP hit): Organize still shows.
        if (onOrganize != null) {
          final shown = _savedThisRun.firstWhere((s) => s.unreferenced, orElse: () => _savedThisRun.last);
          showSaveOneFeedback(context, outcome: shown.outcome, onOrganize: onOrganize);
        }
      } else if (summary.counted == 1 && !summary.userStop) {
        showSaveOneFeedback(
          context,
          outcome: queue.lastOutcome,
          cause: queue.firstCause,
          onOrganize: onOrganize,
        );
      } else {
        showSaveRunFeedback(context, summary, onOrganize: onOrganize);
      }
    } finally {
      if (lastOfRun) _savedThisRun.clear();
    }
  }

  /// The files saved in the run, frozen now: the pill may be tapped after the run ends.
  VoidCallback? _organizeCallback(BuildContext context, List<SavedInRun> saved) {
    final platformUrl = ref.read(saveToDriveAvailabilityProvider).platformUrl;
    if (saved.isEmpty || platformUrl == null) return null;
    final organizer = DriveOrganizer(
      client: ref.read(driveIntentClientProvider),
      runner: ref.read(workplaceAccessModeRunnerProvider),
      results: ref.read(saveToDriveResultsProvider.notifier),
      platformUrl: platformUrl,
    );
    return () => unawaited(organizer.organize(context, saved));
  }

  /// Best effort: a failed write is logged and the save result stays.
  void _markEmailSaved(EmailRepository repository, SaveToDriveTarget target) {
    final alreadySet = target.keywords?[savedToDriveKeyword] == true;
    if (alreadySet || !_keywordRequested.add(target.emailKey)) return;
    Future<void> write() => repository.addLabelToEmail(
          target.session,
          target.accountId,
          target.emailId,
          savedToDriveKeyword,
        );
    unawaited(
      // One immediate retry: a single-attachment email has no later save to retry on.
      write()
          .catchError((Object error, StackTrace stack) =>
              isSavedToDriveKeywordRefused(error) || isUrgentException(error)
                  ? Future<void>.error(error, stack)
                  : write())
          .catchError((Object error, StackTrace stack) {
        if (isSavedToDriveKeywordRefused(error)) {
          // The server refuses it again on every try, so the email stays requested.
          logWarning('DriveSaveSession::markSavedToDrive: refused: $error');
          return;
        }
        // A transient failure must not block the keyword on the next save.
        _keywordRequested.remove(target.emailKey);
        logError('DriveSaveSession::markSavedToDrive: failed', exception: error, stackTrace: stack);
        // A 401 takes the user to re-login, like the blob URL mint (ADR-0103).
        handleUrgentExceptionIfNeeded(exception: error);
      }),
    );
  }

  void _writeOutcome(
    SaveToDriveResultsNotifier results,
    SaveToDriveTarget target,
    DriveUploadOutcome outcome,
    int generation,
  ) {
    final result = blobResultOf(outcome, DateTime.now());
    if (result == null) return;
    final blobId = target.attachment.blobId!.value;
    results.writeSaveOutcome(
      EmailResultsScope(
        accountId: target.accountId,
        emailKey: target.emailKey,
        generation: generation,
      ),
      blobId,
      result,
    );
    if (result is BlobNotConfirmedResult && ref.mounted) {
      ref
          .read(driveLookupSessionProvider(key).notifier)
          .scheduleRecovery(target.accountId, target.emailKey, blobId, result.dispatchedAt);
    }
  }

  /// Waits for the file's recovery LOOKUP, then, once per queue run, for its email's LOOKUP
  /// (the stored answer when fresh, the running one, or a new one). No answer permits saving.
  Future<bool> _isSavedAlready(
    EmailSaveQueue queue,
    SaveToDriveTarget target,
    SaveToDriveResultsNotifier results,
  ) async {
    final lookup = ref.read(driveLookupSessionProvider(key).notifier);
    await _untilCancelled(queue, lookup.recoveryOf(target.blobKey));
    if (!queue.askedDrive) {
      queue.askedDrive = true;
      await _untilCancelled(queue, lookup.ensure(target.emailKey, forBlob: target.blobKey));
    }
    if (!ref.mounted || queue.cancel.isCancelled) return true;
    return results.resultOf(target.emailKey, target.attachment.blobId!.value)?.showsSaved == true;
  }

  /// A Stop must not wait for a LOOKUP that the whole view shares.
  Future<void> _untilCancelled(EmailSaveQueue queue, Future<void>? work) =>
      work == null ? Future.value() : Future.any([work, queue.cancel.whenCancelled]);
}
