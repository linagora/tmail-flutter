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
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/foreground_gate_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/ios_background_task_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/saved_to_drive_keyword_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_support_notifier.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:workplace/domain/entity/bridge_policy.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';
import 'package:workplace/domain/usecase/workplace_closure_call.dart';
import 'package:workplace/presentation/intent_client/drive_intent_cancel_signal.dart';

part 'drive_save_session_notifier.g.dart';

/// Save queues of one conversation view, one per email, run one after another
/// in start order with one UPLOAD at a time. State: blob key -> what it is doing.
/// Leaving the view disposes it: the running upload is cut and nothing shows.
@riverpod
class DriveSaveSession extends _$DriveSaveSession {
  final _queues = <String, EmailSaveQueue>{};
  final _keywordRequested = <String>{};
  late final _uploader = DriveAttachmentUploader(ref);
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
      _setIdle(queue.stopByUser());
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
    _setIdle(queue.dropPending());
    _announceSafely(queue);
    _publishProgress();
  }

  /// One Workplace session for the whole run. A failed exchange ends the run as unreachable.
  Future<void> _runInSession(EmailSaveQueue queue) async {
    try {
      final platformUrl = ref.read(saveToDriveAvailabilityProvider).platformUrl;
      if (platformUrl == null) return await _runQueue(queue, null);
      queue.platformUrl = platformUrl;
      await ref.read(workplaceAccessModeRunnerProvider).run(
            platformUrl,
            WorkplaceClosureCall<void>(
              BridgePolicy.noBearerReplay,
              (mode) => _runQueue(queue, (platformUrl: platformUrl, accessMode: mode)),
            ),
          );
    } catch (error, stack) {
      if (isDriveUnreachableError(error)) {
        logWarning('DriveSaveSession::session: Drive could not be reached: ${error.runtimeType}');
      } else {
        logError('DriveSaveSession::session: failed', exception: error, stackTrace: stack);
      }
      queue.failSession();
      // The next email would fail in the background the same way.
      if (ref.mounted && _queues.length > 1) {
        await ref.read(foregroundGateProvider)(queue.cancel.whenCancelled);
      }
    }
  }

  Future<void> _runQueue(EmailSaveQueue queue, DriveRunSession? run) async {
    while (_canRun(queue)) {
      final item = queue.take();
      final needsForeground = await _runOne(queue, item, run);
      if (!ref.mounted) return;
      _setIdle([item]);
      _publishProgress();
      // After the blob left `saving`, so a recovery LOOKUP hit can still be merged.
      if (needsForeground) await ref.read(foregroundGateProvider)(queue.cancel.whenCancelled);
    }
  }

  bool _canRun(EmailSaveQueue queue) =>
      ref.mounted && queue.hasPending && !queue.cancel.isCancelled;

  /// Never throws, so one failed save cannot stop the saves queued behind it.
  /// True when the queue should wait for the app to be back: the file was cut, or it
  /// failed in the background and more files are queued in the view.
  Future<bool> _runOne(
    EmailSaveQueue queue,
    QueuedSave item,
    DriveRunSession? run,
  ) async {
    final target = item.target;
    try {
      final results = ref.read(saveToDriveResultsProvider.notifier);
      final support = ref.read(saveToDriveSupportProvider.notifier);
      final repository = ref.read(savedToDriveKeywordRepositoryProvider);
      // Still queued while Drive is asked: a hit must be able to mark it saved.
      if (await _isSavedAlready(queue, target, results)) {
        queue.cancel.isCancelled ? queue.cut() : queue.foundSaved();
        return false;
      }
      if (!ref.mounted) return false;
      state = {...state, target.blobKey: BlobActivity.saving};
      final end = await _uploadWithBackgroundTime(queue, target, run);
      _record(queue, item, end.result, results, support, repository);
      final outcome = end.result.outcome;
      if (end.expired || outcome is DriveUploadUnconfirmed) return true;
      final saved = outcome is DriveUploadSaved || outcome is DriveUploadSavedUnreferenced;
      // The next file would fail in the background the same way.
      return end.backgrounded && !saved && (queue.hasPending || _queues.length > 1);
    } catch (error, stack) {
      logError('DriveSaveSession::run: failed', exception: error, stackTrace: stack);
      queue.cut();
    }
    return false;
  }

  /// iOS holds background time for the file in flight. When it runs out the file is
  /// cut: not confirmed after dispatch, not saved before. A stop cuts it as well.
  Future<({SaveOneEnd result, bool expired, bool backgrounded})> _uploadWithBackgroundTime(
    EmailSaveQueue queue,
    SaveToDriveTarget target,
    DriveRunSession? run,
  ) async {
    final background = ref.read(iosBackgroundTaskProvider);
    final fileCancel = DriveIntentCancelSignal();
    final unlink = queue.cancel.onCancel(fileCancel.cancel);
    final watch = ref.read(backgroundWatcherProvider)();
    var expired = false;
    var backgrounded = false;
    try {
      final result = await background.run(
        // Read as the upload ends: ending the background task takes a round trip.
        () async {
          // The view may be left while iOS grants the time.
          if (!ref.mounted) return const SaveOneSilent();
          final end = await _uploader.upload(target, fileCancel, run);
          backgrounded = watch.wasBackgrounded();
          if (expired && _isStoppedUnsent(end)) {
            return const SaveOneNotStarted(SaveToDriveFailureCause.unreachable);
          }
          return _unconfirmedIfBackgrounded(end, backgrounded);
        },
        onExpire: () {
          expired = true;
          fileCancel.cancel();
        },
      );
      return (result: result, expired: expired, backgrounded: backgrounded);
    } finally {
      watch.stop();
      unlink();
    }
  }

  /// Cut before anything was sent. When iOS did it, the user needs a cause.
  bool _isStoppedUnsent(SaveOneEnd end) {
    final outcome = end.outcome;
    return outcome is DriveUploadNotSaved && outcome.reason == DriveNotSavedReason.stopped;
  }

  /// An error Drive reports after the app left the foreground may come from the cut:
  /// the file may be stored, so it is not confirmed. A full Drive stays definitive.
  SaveOneEnd _unconfirmedIfBackgrounded(SaveOneEnd end, bool backgrounded) {
    final outcome = end.outcome;
    if (!backgrounded || outcome is! DriveUploadNotSaved) return end;
    final dispatchedAt = outcome.dispatchedAt;
    final mayBeCut = outcome.reason == DriveNotSavedReason.uploadError ||
        outcome.reason == DriveNotSavedReason.cancelled;
    // Never sent: nothing can be stored in Drive.
    if (dispatchedAt == null || !mayBeCut) return end;
    return SaveOneUploaded(
      DriveUploadUnconfirmed(DriveUnconfirmedReason.backgrounded, dispatchedAt: dispatchedAt),
    );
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
    SavedInRun? saved;
    if (outcome is DriveUploadSaved || outcome is DriveUploadSavedUnreferenced) {
      final scope = EmailResultsScope(
        accountId: target.accountId,
        emailKey: target.emailKey,
        generation: item.generation,
      );
      saved = SavedInRun.of(scope, target.attachment.blobId!.value, outcome!);
    }
    // Ended before the keyword write, so a throw there cannot change the count.
    queue.ended(end, saved);
    if (saved != null) _markEmailSaved(repository, target);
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
    _setIdle(queue.stopOn(cause!));
    for (final waiting in _queues.values.where((other) => !identical(other, queue)).toList()) {
      _discard(waiting);
    }
  }

  void _setIdle(List<QueuedSave> items) {
    for (final item in items) {
      state = {...state}..remove(item.target.blobKey);
    }
  }

  void _discard(EmailSaveQueue queue) {
    _setIdle(queue.discard());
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
  /// Its Organize moves only what this run saved.
  void _announce(EmailSaveQueue queue) {
    final context = ref.mounted ? currentOverlayContext : null;
    if (context == null || !context.mounted) return;
    final summary = queue.summary;
    if (summary.isEmpty) return;
    final onOrganize = _organizeCallback(context, queue);
    if (summary.counted == 1 && !summary.userStop) {
      showSaveOneFeedback(
        context,
        outcome: queue.lastOutcome,
        cause: summary.cause,
        onOrganize: onOrganize,
      );
    } else {
      showSaveRunFeedback(context, summary, onOrganize: onOrganize);
    }
  }

  /// The files saved in the run, frozen now: the pill may be tapped after the run ends.
  VoidCallback? _organizeCallback(BuildContext context, EmailSaveQueue queue) {
    final saved = queue.savedFiles;
    final platformUrl = queue.platformUrl;
    final available = ref.read(saveToDriveAvailabilityProvider).platformUrl != null;
    if (saved.isEmpty || platformUrl == null || !available) return null;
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
    // A Stop during that wait starts no LOOKUP.
    if (!ref.mounted || queue.cancel.isCancelled) return true;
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
